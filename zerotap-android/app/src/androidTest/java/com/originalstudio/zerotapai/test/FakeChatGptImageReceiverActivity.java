package com.originalstudio.zerotapai.test;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;

import java.io.ByteArrayOutputStream;
import java.io.DataOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;

/**
 * Test-APK-only stand-in for ChatGPT's Android image share receiver.
 *
 * The Activity is started in the test APK's process, separate from the
 * instrumentation runner. It publishes its receipt to the test APK's private
 * cache so the runner can verify delivery across that process boundary.
 */
public final class FakeChatGptImageReceiverActivity extends Activity {
    public static final String RECEIPT_FILE_NAME = "zerotap-share-receipt.bin";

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
            if (imageUri == null) {
                throw new IllegalArgumentException("EXTRA_STREAM did not contain an image URI.");
            }
            input = getContentResolver().openInputStream(imageUri);
            if (input == null) {
                throw new IllegalStateException("ContentResolver returned no stream.");
            }
            ByteArrayOutputStream output = new ByteArrayOutputStream();
            byte[] buffer = new byte[8192];
            int count;
            while ((count = input.read(buffer)) != -1) {
                if (count > 0) output.write(buffer, 0, count);
            }
            imageBytes = output.toByteArray();
        } catch (Exception error) {
            String message = error.getMessage() == null ? "image read failed" : error.getMessage();
            readError = error.getClass().getSimpleName() + ": " + message;
        } finally {
            if (input != null) {
                try {
                    input.close();
                } catch (Exception ignored) {
                    // Preserve the primary image-read error.
                }
            }
        }

        try {
            publishReceipt(
                    shareIntent.getAction(),
                    shareIntent.getType(),
                    shareIntent.getStringExtra(Intent.EXTRA_TEXT),
                    imageUri,
                    clipUri,
                    imageBytes,
                    readError
            );
        } catch (Exception error) {
            throw new IllegalStateException("Could not publish the ACTION_SEND receipt.", error);
        }
        finish();
    }

    private void publishReceipt(
            String action,
            String mimeType,
            String prompt,
            Uri imageUri,
            Uri clipDataUri,
            byte[] imageBytes,
            String readError
    ) throws Exception {
        File receiptFile = new File(getCacheDir(), RECEIPT_FILE_NAME);
        File temporaryFile = new File(getCacheDir(), RECEIPT_FILE_NAME + ".tmp");

        try (DataOutputStream output = new DataOutputStream(new FileOutputStream(temporaryFile))) {
            output.writeUTF(action == null ? "" : action);
            output.writeUTF(mimeType == null ? "" : mimeType);
            output.writeUTF(prompt == null ? "" : prompt);
            output.writeUTF(imageUri == null ? "" : imageUri.toString());
            output.writeUTF(clipDataUri == null ? "" : clipDataUri.toString());
            output.writeUTF(readError == null ? "" : readError);
            output.writeInt(imageBytes == null ? -1 : imageBytes.length);
            if (imageBytes != null) output.write(imageBytes);
            output.flush();
        }

        if (receiptFile.exists() && !receiptFile.delete()) {
            temporaryFile.delete();
            throw new IllegalStateException("Could not replace the previous screenshot receipt.");
        }
        if (!temporaryFile.renameTo(receiptFile)) {
            temporaryFile.delete();
            throw new IllegalStateException("Could not atomically publish the screenshot receipt.");
        }
    }
}
