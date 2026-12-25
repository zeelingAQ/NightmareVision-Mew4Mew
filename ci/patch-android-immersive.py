#!/usr/bin/env python3
"""让 lime 生成的安卓窗口真正铺满整块屏幕。

模组缩窗口时画外露出的那条灰带，其实是安卓系统栏：横屏时导航栏钉在侧边，
宽度正好 80~90px，和状态栏同一套配色，所以看起来像「灰边」。只把 Flixel 的
背景设黑是没用的，系统栏压在应用窗口之上。

做法：patch lime 的 GameActivity，onCreate / 每次拿到焦点都进沉浸式
（HIDE_NAVIGATION | FULLSCREEN | IMMERSIVE_STICKY），并允许画进刘海区。
找不到模板时打印诊断并正常退出，不阻断构建。
"""
import pathlib
import sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".haxelib/lime/git")

IMM = '''
	// [patch-android-immersive] 隐藏状态栏与导航栏，让画面铺满整块屏幕
	private void applyImmersiveMode() {
		try {
			android.view.Window w = getWindow();
			w.addFlags(android.view.WindowManager.LayoutParams.FLAG_FULLSCREEN);
			android.view.View decor = w.getDecorView();
			decor.setSystemUiVisibility(
				android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE
				| android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
				| android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
				| android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
				| android.view.View.SYSTEM_UI_FLAG_FULLSCREEN
				| android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
			if (android.os.Build.VERSION.SDK_INT >= 28) {
				android.view.WindowManager.LayoutParams lp = w.getAttributes();
				lp.layoutInDisplayCutoutMode =
					android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
				w.setAttributes(lp);
			}
		} catch (Throwable t) {
			System.err.println("[patch-android-immersive] failed: " + t);
		}
	}

	@Override
	public void onWindowFocusChanged(boolean hasFocus) {
		super.onWindowFocusChanged(hasFocus);
		if (hasFocus) applyImmersiveMode();
	}

'''

def patch_game_activity(path: pathlib.Path) -> bool:
    src = path.read_text(encoding="utf-8")
    if "applyImmersiveMode" in src:
        print(f"[patch-android-immersive] already patched: {path}")
        return True

    anchor = "	public void onCreate("
    if anchor not in src:
        anchor = "\tpublic void onCreate("
    if anchor not in src:
        print(f"[patch-android-immersive] onCreate anchor missing in {path}")
        return False

    src = src.replace(anchor, IMM + anchor, 1)

    super_call = "		super.onCreate(savedInstanceState);"
    if super_call not in src:
        super_call = "\t\tsuper.onCreate(savedInstanceState);"
    if super_call in src:
        src = src.replace(super_call, super_call + "\n\t\tapplyImmersiveMode();", 1)
    else:
        print(f"[patch-android-immersive] super.onCreate missing in {path}")
        return False

    path.write_text(src, encoding="utf-8")
    print(f"[patch-android-immersive] patched {path}")
    return True

candidates = list(root.rglob("GameActivity.java"))
print(f"[patch-android-immersive] GameActivity candidates: {[str(p) for p in candidates]}")
ok = any(patch_game_activity(p) for p in candidates) if candidates else False

for mani in root.rglob("AndroidManifest.xml"):
    if "template" not in str(mani):
        continue
    text = mani.read_text(encoding="utf-8")
    if "Theme.NoTitleBar.Fullscreen" in text:
        print(f"[patch-android-immersive] manifest already fullscreen: {mani}")
        continue
    if 'android:theme=' in text:
        import re
        text2 = re.sub(r'android:theme="[^"]*"', 'android:theme="@android:style/Theme.NoTitleBar.Fullscreen"', text, count=1)
        mani.write_text(text2, encoding="utf-8")
        print(f"[patch-android-immersive] manifest theme forced: {mani}")

print("[patch-android-immersive] done, ok=" + str(ok))
sys.exit(0)
