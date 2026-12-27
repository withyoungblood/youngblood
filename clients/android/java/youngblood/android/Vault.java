package youngblood.android;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import android.util.Log;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.Key;
import java.security.KeyStore;
import java.security.UnrecoverableKeyException;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.spec.GCMParameterSpec;

/**
 * Keeps secrets in the app's private storage, encrypted with a key that Android's key store never hands out.
 * vault.blood says what each method does.
 */
final class Vault {
    private static final String STORE = "AndroidKeyStore", KEY = "youngblood", CIPHER = "AES/GCM/NoPadding";
    /** The bytes of the random number before each secret, and the bits of the check after it. */
    private static final int NONCE = 12, TAG_BITS = 128;
    private static volatile SharedPreferences saved;

    static void open(Context context) { saved = context.getApplicationContext().getSharedPreferences("vault", Context.MODE_PRIVATE); }

    /** bridge.c calls this and the methods below. Returns an empty array without a secret, and null if it can't be read. */
    @SuppressWarnings("unused")
    private static byte[] get(byte[] name) {
        try {
            String text = saved.getString(text(name), null);
            if (text == null) return new byte[0];
            byte[] box = Base64.decode(text, Base64.NO_WRAP);
            Cipher cipher = Cipher.getInstance(CIPHER);
            cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(TAG_BITS, box, 0, NONCE));
            cipher.updateAAD(name); // or one server's token could be passed off as another's
            return cipher.doFinal(box, NONCE, box.length - NONCE);
        } catch (GeneralSecurityException | IOException | RuntimeException e) {
            report("read", e);
            return null;
        }
    }

    @SuppressWarnings("unused")
    private static boolean set(byte[] name, byte[] secret) {
        try {
            Cipher cipher = Cipher.getInstance(CIPHER);
            cipher.init(Cipher.ENCRYPT_MODE, key());
            cipher.updateAAD(name);
            byte[] nonce = cipher.getIV(), sealed = cipher.doFinal(secret);
            if (nonce.length != NONCE) throw new GeneralSecurityException();
            byte[] box = Arrays.copyOf(nonce, NONCE + sealed.length);
            System.arraycopy(sealed, 0, box, NONCE, sealed.length);
            return saved.edit().putString(text(name), Base64.encodeToString(box, Base64.NO_WRAP)).commit();
        } catch (GeneralSecurityException | IOException | RuntimeException e) {
            report("save", e);
            return false;
        }
    }

    @SuppressWarnings("unused")
    private static boolean delete(byte[] name) { return saved.edit().remove(text(name)).commit(); }

    private static Key key() throws GeneralSecurityException, IOException {
        KeyStore store = KeyStore.getInstance(STORE);
        store.load(null);
        try {
            Key key = store.getKey(KEY, null);
            if (key != null) return key;
        } catch (UnrecoverableKeyException e) {
            store.deleteEntry(KEY); // at worst the user has to sign in once more
        }
        KeyGenerator maker = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, STORE);
        maker.init(new KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build());
        return maker.generateKey();
    }

    private static String text(byte[] bytes) { return new String(bytes, StandardCharsets.UTF_8); }

    /** Says what went wrong, but never what was saved. */
    private static void report(String action, Exception e) {
        Log.w("Youngblood", "Could not " + action + " the session: " + e.getClass().getSimpleName());
    }

    private Vault() {}
}
