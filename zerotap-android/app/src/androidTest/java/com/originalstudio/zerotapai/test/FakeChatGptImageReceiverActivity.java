package com.originalstudio.zerotapai.test;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;

/** Test-only receiver for the Android screenshot ACTION_SEND integration test. */
public final class FakeChatGptImageReceiverActivity extends Activity {
    public static final String ACTION_SHARE_RECEIPT = "com.originalstudio.zerotapai.test.ACTION_SHARE_RECEIPT";
    public static final String EXTRA_RECEIPT_TARGET_PACKAGE = "com.originalstudio.zerotapai.test.EXTRA_RECEIPT_TARGET_PACKAGE";
    public static final String EXTRA_RECEIVED_ACTION = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_ACTION";
    public static final String EXTRA_RECEIVED_MIME = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_MIME";
    public static final String EXTRA_RECEIVED_PROMPT = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_PROMPT";
    public static final String EXTRA_RECEIVED_IMAGE_URI = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_IMAGE_URI";
    public static final String EXTRA_RECEIVED_CLIP_URI = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_CLIP_URI";
    public static final String EXTRA_RECEIVED_READ_ERROR = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_READ_ERROR";
    public static final String EXTRA_RECEIVED_IMAGE_BYTES = "com.originalstudio.zerotapai.test.EXTRA_RECEIVED_IMAGE_BYTES";

    @SuppressWarnings("deprecation")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Intent shareIntent = getIntent();
        Uri imageUri;
        if (Build.VERSION.SDK_INT >= 33) {
            imageUri = shareIntent.getParcelableExtra(Intent.EXTRA_STREAM, Uri.class);
        } else {
            imageUri = shareIntent.getParcelableExtra(Intent.EXTRA_STREAM);
        }
        Uri clipUri = null;
        if (shareIntent.getClipData() != null && shareIntent.getClipData().getItemCount() > 0) {
            clipUri = shareIntent.getClipData().getItemAt(0).getUri();
        }

        byte[] imageBytes = null;
        String readError = null;
        InputStream input = null;
        try {
            if (imageUri == null) throw new IllegalArgumentException("EXTRA_STREAM did not contain an image URI.");
            input = getContentResolver().openInputStream(imageUri);
            if (input == null) throw new IllegalStateException("ContentResolver returned no stream.");
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) != -1) if (count > 0) output.write(buffer, 0, count);
            imageBytes = output.toByteArray();
        } catch (Exception error) {
            String message = error.getMessage() == null ? "image read failed" : error.getMessage();
            readError = error.getClass().getSimpleName() + ": " + message;
        } finally {
            if (input != null) {
                try { input.close(); } catch (Exception ignored) { /* Preserve primary read error. */ }
            }
        }

        String targetPackage = shareIntent.getStringExtra(EXTRA_RECEIPT_TARGET_PACKAGE);
        if (targetPackage == null || targetPackage.trim().isEmpty()) {
            throw new IllegalArgumentException("The screenshot receipt target package is missing.");
        }
        Intent receipt = new Intent(ACTION_SHARE_RECEIPT);
        receipt.setPackage(targetPackage);
        receipt.putExtra(EXTRA_RECEIVED_ACTION, shareIntent.getAction());
        receipt.putExtra(EXTRA_RECEIVED_MIME, shareIntent.getType());
        receipt.putExtra(EXTRA_RECEIVED_PROMPT, shareIntent.getStringExtra(Intent.EXTRA_TEXT));
        receipt.putExtra(EXTRA_RECEIVED_IMAGE_URI, imageUri == null ? "" : imageUri.toString());
        receipt.putExtra(EXTRA_RECEIVED_CLIP_URI, clipUri == null ? "" : clipUri.toString());
        receipt.putExtra(EXTRA_RECEIVED_READ_ERROR, readError == null ? "" : readError);
        receipt.putExtra(EXTRA_RECEIVED_IMAGE_BYTES, imageBytes);
        getApplicationContext().sendBroadcast(receipt);
        finish();
    }
}
