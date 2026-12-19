package com.vbcarvalho.wavemaker.camera;

import android.Manifest;
import android.app.Activity;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Bundle;
import android.provider.MediaStore;
import android.util.Log;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;

public class WavemakerCameraPlugin extends GodotPlugin {
	private static final String TAG = "WavemakerCamera";
	private static final String PREFS = "wm_cam_prefs";
	private static final int REQ_CAMERA = 49101;
	private static final int REQ_GALLERY = 49102;
	private static final int REQ_PERM_CAM = 49103;

	private static volatile String sTargetPath = "";
	private static volatile String sPendingResult = "";

	public WavemakerCameraPlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "WavemakerCamera";
	}

	@UsedByGodot
	public String pollResult() {
		String r = sPendingResult;
		if (r != null && !r.isEmpty()) {
			sPendingResult = "";
			return r;
		}
		return "";
	}

	private void rememberTarget(Activity act, String outPath) {
		sTargetPath = outPath;
		sPendingResult = "";
		if (act != null) {
			SharedPreferences sp = act.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
			sp.edit().putString("target_path", outPath).apply();
		}
		try {
			File outFile = new File(outPath);
			File flag = new File(outFile.getParentFile(), "face_new.flag");
			if (flag.exists()) flag.delete();
		} catch (Exception ignored) {
		}
	}

	private String resolveTarget(Activity act) {
		if (sTargetPath != null && !sTargetPath.isEmpty()) {
			return sTargetPath;
		}
		if (act != null) {
			SharedPreferences sp = act.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
			String saved = sp.getString("target_path", "");
			if (saved != null && !saved.isEmpty()) {
				return saved;
			}
			return new File(act.getFilesDir(), "face_raw.png").getAbsolutePath();
		}
		return "";
	}

	@UsedByGodot
	public void captureSelfie(String outPath) {
		final Activity act = getActivity();
		rememberTarget(act, outPath);
		if (act == null) {
			sPendingResult = "ERR";
			return;
		}
		act.runOnUiThread(() -> {
			if (act.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
				act.requestPermissions(new String[]{Manifest.permission.CAMERA}, REQ_PERM_CAM);
				return;
			}
			launchCameraIntent(act);
		});
	}

	private void launchCameraIntent(Activity act) {
		try {
			File capFile = SelfieProvider.getCaptureFile(act);
			if (capFile.exists()) {
				capFile.delete();
			}
			Uri outUri = SelfieProvider.getCaptureUri();
			Intent intent = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
			intent.putExtra(MediaStore.EXTRA_OUTPUT, outUri);
			intent.setClipData(ClipData.newRawUri("selfie", outUri));
			intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_GRANT_READ_URI_PERMISSION);
			intent.putExtra("android.intent.extras.CAMERA_FACING", 1);
			intent.putExtra("android.intent.extras.LENS_FACING_FRONT", 1);
			intent.putExtra("android.intent.extra.USE_FRONT_CAMERA", true);
			Log.i(TAG, "Launching ACTION_IMAGE_CAPTURE -> " + outUri);
			act.startActivityForResult(intent, REQ_CAMERA);
		} catch (Exception e) {
			Log.e(TAG, "Failed launching camera intent", e);
			sPendingResult = "ERR";
		}
	}

	@UsedByGodot
	public void pickPhoto(String outPath) {
		final Activity act = getActivity();
		rememberTarget(act, outPath);
		if (act == null) {
			sPendingResult = "ERR";
			return;
		}
		act.runOnUiThread(() -> {
			try {
				Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
				intent.setType("image/*");
				intent.addCategory(Intent.CATEGORY_OPENABLE);
				act.startActivityForResult(Intent.createChooser(intent, "Escolher Foto"), REQ_GALLERY);
			} catch (Exception e) {
				Log.e(TAG, "Failed launching photo picker", e);
				sPendingResult = "ERR";
			}
		});
	}

	@Override
	public void onMainRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
		if (requestCode == REQ_PERM_CAM) {
			Activity act = getActivity();
			if (act != null && grantResults != null && grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
				act.runOnUiThread(() -> launchCameraIntent(act));
			} else {
				sPendingResult = "CANCEL";
			}
		}
	}

	@Override
	public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
		if (requestCode != REQ_CAMERA && requestCode != REQ_GALLERY) {
			return;
		}
		if (resultCode != Activity.RESULT_OK) {
			Log.i(TAG, "Capture cancelled, resultCode=" + resultCode);
			sPendingResult = "CANCEL";
			return;
		}
		Activity act = getActivity();
		if (act == null) {
			sPendingResult = "ERR";
			return;
		}
		String dstPath = resolveTarget(act);
		if (dstPath.isEmpty()) {
			sPendingResult = "ERR";
			return;
		}
		try {
			Bitmap bmp = null;
			if (requestCode == REQ_CAMERA) {
				File capFile = SelfieProvider.getCaptureFile(act);
				if (capFile.exists() && capFile.length() > 256) {
					Log.i(TAG, "Decoding full-res EXTRA_OUTPUT file len=" + capFile.length());
					bmp = decodeFileUpright(capFile);
				}
				if (bmp == null && data != null) {
					Bundle extras = data.getExtras();
					if (extras != null && extras.get("data") instanceof Bitmap) {
						Log.i(TAG, "Using fallback thumbnail bitmap from extras");
						bmp = (Bitmap) extras.get("data");
					} else if (data.getData() != null) {
						Log.i(TAG, "Using fallback URI from camera intent");
						bmp = decodeUriUpright(act, data.getData());
					}
				}
			} else if (data != null && data.getData() != null) {
				bmp = decodeUriUpright(act, data.getData());
			}
			if (bmp != null) {
				bmp = scaleDown(bmp, 512);
				File outFile = new File(dstPath);
				File parent = outFile.getParentFile();
				if (parent != null && !parent.exists()) {
					parent.mkdirs();
				}
				try (FileOutputStream fos = new FileOutputStream(outFile)) {
					bmp.compress(Bitmap.CompressFormat.PNG, 100, fos);
					fos.flush();
				}
				File flagFile = new File(outFile.getParentFile(), "face_new.flag");
				try (FileOutputStream ff = new FileOutputStream(flagFile)) {
					ff.write('1');
					ff.flush();
				}
				Log.i(TAG, "Saved selfie PNG " + bmp.getWidth() + "x" + bmp.getHeight() + " -> " + outFile.getAbsolutePath());
				sPendingResult = "OK";
			} else {
				Log.e(TAG, "Camera returned RESULT_OK without image payload");
				sPendingResult = "ERR";
			}
		} catch (Exception e) {
			Log.e(TAG, "Error processing captured selfie", e);
			sPendingResult = "ERR";
		}
	}

	private Bitmap decodeFileUpright(File f) throws Exception {
		ByteArrayOutputStream baos = new ByteArrayOutputStream((int) Math.min(f.length(), 8 * 1024 * 1024));
		try (InputStream is = new FileInputStream(f)) {
			byte[] buf = new byte[16384];
			int n;
			while ((n = is.read(buf)) > 0) {
				baos.write(buf, 0, n);
			}
		}
		return decodeBytesUpright(baos.toByteArray());
	}

	private Bitmap decodeUriUpright(Activity act, Uri uri) throws Exception {
		ByteArrayOutputStream baos = new ByteArrayOutputStream();
		try (InputStream is = act.getContentResolver().openInputStream(uri)) {
			if (is == null) return null;
			byte[] buf = new byte[16384];
			int n;
			while ((n = is.read(buf)) > 0) {
				baos.write(buf, 0, n);
			}
		}
		return decodeBytesUpright(baos.toByteArray());
	}

	private Bitmap decodeBytesUpright(byte[] bytes) {
		int rot = 0;
		boolean flipH = false;
		try {
			ExifInterface exif = new ExifInterface(new ByteArrayInputStream(bytes));
			int ori = exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
			switch (ori) {
				case ExifInterface.ORIENTATION_FLIP_HORIZONTAL:
					flipH = true;
					break;
				case ExifInterface.ORIENTATION_ROTATE_180:
					rot = 180;
					break;
				case ExifInterface.ORIENTATION_FLIP_VERTICAL:
					rot = 180;
					flipH = true;
					break;
				case ExifInterface.ORIENTATION_TRANSPOSE:
					rot = 90;
					flipH = true;
					break;
				case ExifInterface.ORIENTATION_ROTATE_90:
					rot = 90;
					break;
				case ExifInterface.ORIENTATION_TRANSVERSE:
					rot = 270;
					flipH = true;
					break;
				case ExifInterface.ORIENTATION_ROTATE_270:
					rot = 270;
					break;
				default:
					break;
			}
		} catch (Exception ignored) {
		}
		BitmapFactory.Options opts = new BitmapFactory.Options();
		opts.inJustDecodeBounds = true;
		BitmapFactory.decodeByteArray(bytes, 0, bytes.length, opts);
		int sample = 1;
		while (Math.max(opts.outWidth, opts.outHeight) / sample > 1024) {
			sample *= 2;
		}
		BitmapFactory.Options dOpts = new BitmapFactory.Options();
		dOpts.inSampleSize = sample;
		Bitmap bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.length, dOpts);
		if (bmp != null && (rot != 0 || flipH)) {
			Matrix m = new Matrix();
			if (flipH) {
				m.postScale(-1.0f, 1.0f);
			}
			if (rot != 0) {
				m.postRotate(rot);
			}
			bmp = Bitmap.createBitmap(bmp, 0, 0, bmp.getWidth(), bmp.getHeight(), m, true);
		}
		return bmp;
	}

	private Bitmap scaleDown(Bitmap src, int maxDim) {
		int w = src.getWidth();
		int h = src.getHeight();
		int mx = Math.max(w, h);
		if (mx <= maxDim) return src;
		float sc = (float) maxDim / (float) mx;
		int nw = Math.max(64, Math.round(w * sc));
		int nh = Math.max(64, Math.round(h * sc));
		return Bitmap.createScaledBitmap(src, nw, nh, true);
	}
}
