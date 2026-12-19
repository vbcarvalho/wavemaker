package com.vbcarvalho.wavemaker.camera;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.MatrixCursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;

import java.io.File;
import java.io.FileNotFoundException;
import java.io.IOException;

public class SelfieProvider extends ContentProvider {
	public static final String AUTHORITY = "com.vbcarvalho.wavemaker.selfieprovider";
	public static final String FILE_NAME = "selfie_capture.jpg";

	public static File getCaptureFile(Context ctx) {
		File dir = new File(ctx.getCacheDir(), "wm_camera");
		if (!dir.exists()) {
			dir.mkdirs();
		}
		return new File(dir, FILE_NAME);
	}

	public static Uri getCaptureUri() {
		return Uri.parse("content://" + AUTHORITY + "/" + FILE_NAME);
	}

	@Override
	public boolean onCreate() {
		return true;
	}

	@Override
	public String getType(Uri uri) {
		return "image/jpeg";
	}

	@Override
	public Cursor query(Uri uri, String[] projection, String selection, String[] selectionArgs, String sortOrder) {
		Context ctx = getContext();
		File f = ctx != null ? getCaptureFile(ctx) : null;
		String[] cols = projection != null ? projection : new String[]{OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE};
		MatrixCursor mc = new MatrixCursor(cols, 1);
		Object[] row = new Object[cols.length];
		for (int i = 0; i < cols.length; i++) {
			if (OpenableColumns.DISPLAY_NAME.equals(cols[i])) {
				row[i] = FILE_NAME;
			} else if (OpenableColumns.SIZE.equals(cols[i])) {
				row[i] = (f != null && f.exists()) ? f.length() : 0L;
			} else {
				row[i] = null;
			}
		}
		mc.addRow(row);
		return mc;
	}

	@Override
	public ParcelFileDescriptor openFile(Uri uri, String mode) throws FileNotFoundException {
		Context ctx = getContext();
		if (ctx == null) {
			throw new FileNotFoundException("No context");
		}
		File f = getCaptureFile(ctx);
		int pfdMode = ParcelFileDescriptor.parseMode(mode);
		if ((pfdMode & ParcelFileDescriptor.MODE_WRITE_ONLY) != 0 || (pfdMode & ParcelFileDescriptor.MODE_READ_WRITE) != 0) {
			try {
				if (!f.exists()) {
					f.createNewFile();
				}
			} catch (IOException e) {
				throw new FileNotFoundException(e.getMessage());
			}
		}
		return ParcelFileDescriptor.open(f, pfdMode);
	}

	@Override
	public Uri insert(Uri uri, ContentValues values) {
		return null;
	}

	@Override
	public int delete(Uri uri, String selection, String[] selectionArgs) {
		Context ctx = getContext();
		if (ctx != null) {
			File f = getCaptureFile(ctx);
			if (f.exists() && f.delete()) return 1;
		}
		return 0;
	}

	@Override
	public int update(Uri uri, ContentValues values, String selection, String[] selectionArgs) {
		return 0;
	}
}
