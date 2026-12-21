package com.originalstudio.zerotapai.test;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * Test-APK-only stand-in for ChatGPT's Android image share receiver.
 *
 * This Activity deliberately uses Java only: Android loads it as an Activity
 * from the instrumentation APK's process classloader, which does not reliably
 * share the Kotlin runtime used by the instrumentation runner.
 */
public final class FakeChatGptImageReceiverActivity extends Activity {
    public static final class Receipt {
        private final String action;
        private final String mimeType;
        private final String prompt;
        private final Uri imageUri;
        private final Uri clipDataUri;
        private final byte[] imageBytes;
        private final String readError;

        Receipt(
                String action,
                String mimeType,
                String prompt,
                Uri imageUri,
                Uri clipDataUri,
                byte[] imageBytes,
                String readError
        ) {
            this.action = action;
            this.mimeType = mimeType;
            this.prompt = prompt;
            this.imageUri = imageUri;
            this.clipDataUri = clipDataUri;
            this.imageBytes = imageBytes;
            this.readError = readError;
        }

        public String getAction() { return action; }
        public String getMimeType() { return mimeType; }
        public String getPrompt() { return prompt; }
        public Uri getImageUri() { return imageUri; }
        public Uri getClipDataUri() { return clipDataUri; }
        public byte[] getImageBytes() { return imageBytes; }
        public String getReadError() { return readError; }
    }

    public static volatile Receipt latest;
    private static volatile CountDownLatch receivedLatch = new CountDownLatch(1);

    public static void reset() {
        latest = null;
        receivedLatch = new CountDownLatch(1);
    }

    public static boolean await(long timeout, TimeUnit unit) throws InterruptedException {
        return receivedLatch.await(timeout, unit);
    }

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
                    // The receiver reports the primary read error, if any.
                }
            }
        }

        latest = new Receipt(
                shareIntent.getAction(),
                shareIntent.getType(),
                shareIntent.getStringExtra(Intent.EXTRA_TEXT),
                imageUri,
                clipUri,
                imageBytes,
                readError
        );
        receivedLatch.countDown();
        finish();
    }
}
