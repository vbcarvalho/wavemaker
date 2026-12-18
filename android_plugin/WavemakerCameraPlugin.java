package com.vbcarvalho.wavemaker.camera;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Bundle;
import android.provider.MediaStore;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;

public class WavemakerCameraPlugin extends GodotPlugin {
	private static final int REQ_CAMERA = 49101;
	private static final int REQ_GALLERY = 49102;
	private static final int REQ_PERM_CAM = 49103;

	private volatile String targetPath = "";
	private volatile String pendingResult = "";

	public WavemakerCameraPlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "WavemakerCamera";
	}

	@UsedByGodot
	public String pollResult() {
		String r = pendingResult;
		if (r != null && !r.isEmpty()) {
			pendingResult = "";
			return r;
		}
		return "";
	}

	@UsedByGodot
	public void captureSelfie(String outPath) {
		this.targetPath = outPath;
		this.pendingResult = "";
		final Activity act = getActivity();
		if (act == null) {
			pendingResult = "ERR";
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
			Intent intent = new Intent(MediaStore.ACTION_IMAGE_CAPTURE);
			intent.putExtra("android.intent.extras.CAMERA_FACING", 1);
			intent.putExtra("android.intent.extras.LENS_FACING_FRONT", 1);
			intent.putExtra("android.intent.extra.USE_FRONT_CAMERA", true);
			act.startActivityForResult(intent, REQ_CAMERA);
		} catch (Exception e) {
			pendingResult = "ERR";
		}
	}

	@UsedByGodot
	public void pickPhoto(String outPath) {
		this.targetPath = outPath;
		this.pendingResult = "";
		final Activity act = getActivity();
		if (act == null) {
			pendingResult = "ERR";
			return;
		}
		act.runOnUiThread(() -> {
			try {
				Intent intent = new Intent(Intent.ACTION_GET_CONTENT);
				intent.setType("image/*");
				intent.addCategory(Intent.CATEGORY_OPENABLE);
				act.startActivityForResult(Intent.createChooser(intent, "Escolher Foto"), REQ_GALLERY);
			} catch (Exception e) {
				pendingResult = "ERR";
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
				pendingResult = "CANCEL";
			}
		}
	}

	@Override
	public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
		if (requestCode != REQ_CAMERA && requestCode != REQ_GALLERY) {
			return;
		}
		if (resultCode != Activity.RESULT_OK || data == null) {
			pendingResult = "CANCEL";
			return;
		}
		Activity act = getActivity();
		if (act == null) {
			pendingResult = "ERR";
			return;
		}
		try {
			Bitmap bmp = null;
			if (requestCode == REQ_CAMERA) {
				Bundle extras = data.getExtras();
				if (extras != null && extras.get("data") instanceof Bitmap) {
					bmp = (Bitmap) extras.get("data");
				} else if (data.getData() != null) {
					bmp = decodeUriUpright(act, data.getData());
				}
			} else if (data.getData() != null) {
				bmp = decodeUriUpright(act, data.getData());
			}
			if (bmp != null) {
				bmp = scaleDown(bmp, 512);
				File outFile = new File(targetPath);
				File parent = outFile.getParentFile();
				if (parent != null && !parent.exists()) {
					parent.mkdirs();
				}
				try (FileOutputStream fos = new FileOutputStream(outFile)) {
					bmp.compress(Bitmap.CompressFormat.PNG, 100, fos);
					fos.flush();
				}
				pendingResult = "OK";
			} else {
				pendingResult = "ERR";
			}
		} catch (Exception e) {
			pendingResult = "ERR";
		}
	}

	private Bitmap decodeUriUpright(Activity act, Uri uri) throws Exception {
		ByteArrayOutputStream baos = new ByteArrayOutputStream();
		try (InputStream is = act.getContentResolver().openInputStream(uri)) {
			if (is == null) return null;
			byte[] buf = new byte[8192];
			int n;
			while ((n = is.read(buf)) > 0) {
				baos.write(buf, 0, n);
			}
		}
		byte[] bytes = baos.toByteArray();
		int rot = 0;
		try {
			ExifInterface exif = new ExifInterface(new ByteArrayInputStream(bytes));
			int ori = exif.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL);
			if (ori == ExifInterface.ORIENTATION_ROTATE_90) rot = 90;
			else if (ori == ExifInterface.ORIENTATION_ROTATE_180) rot = 180;
			else if (ori == ExifInterface.ORIENTATION_ROTATE_270) rot = 270;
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
		if (bmp != null && rot != 0) {
			Matrix m = new Matrix();
			m.postRotate(rot);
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
