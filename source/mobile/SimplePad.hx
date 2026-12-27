package mobile;

#if (android || ios)
import flixel.FlxG;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.input.keyboard.FlxKey;

import funkin.utils.FakeWindow;

/**
 * 选人 / 暂停这两屏专用的一套触控。
 *
 * 为什么另起一套：原来那套 `MobileVirtualPad` + `MobileKeyBridge.hitTest` 要经过
 * `FlxCamera` 的 zoom / scroll / x / y / getScreenBounds 一整套换算才敢判断「手指在不在按钮上」。
 * 那套换算在假窗口缩放、暂停子状态换相机、选人临时换 pad 这几种组合下已经证明不可靠
 * ——现象就是按钮画得清清楚楚，按上去毫无反应。
 *
 * 这里只保留**一次**换算：窗口像素 -> 逻辑像素（FlxG.width / stageWidth），
 * 之后全部是纯矩形比较。按钮位置是我们自己写死的逻辑坐标，不存在「和相机对不上」这回事。
 *
 * 只在选人 / 暂停启用。演奏界面仍然走原来那套（那边是可用的）。
 */
class SimplePad
{
	static inline var MODE_OFF:Int = 0;
	static inline var MODE_SELECT:Int = 1;
	static inline var MODE_PAUSE:Int = 2;

	/** 由 PlayState 的 updateMobileInterface 写：正在选人。 */
	public static var selecting:Bool = false;

	static var mode:Int = MODE_OFF;

	static var cam:FlxCamera = null;
	static var owner:Dynamic = null;
	static var btns:Array<PBtn> = [];

	static var touchToKey:Map<Int, Int> = new Map();
	static var keyTouch:Map<Int, Int> = new Map();
	static var lastPress:Map<Int, Float> = new Map();

	static inline var GUARD:Float = 0.12;

	// ---- 布局（逻辑坐标，FlxG.width x FlxG.height 尺度） ----
	static inline var PAD_W:Int = 112;
	static inline var PAD_H:Int = 112;

	static function addBtn(code:FlxKey, x:Int, y:Int, label:String, big:Bool = false):Void
	{
		final w = big ? 140 : PAD_W;
		final h = big ? 140 : PAD_H;

		final spr = new FlxSprite();
		spr.makeGraphic(w, h, 0x66FFFFFF);
		spr.setPosition(x, y);
		spr.scrollFactor.set(0, 0);
		spr.cameras = [cam];
		FlxG.state.add(spr);

		final fs:Int = big ? 54 : 42;
		final txt = new FlxText(0, 0, w, label, fs);
		txt.setFormat(null, fs, 0xFF102030, flixel.text.FlxText.FlxTextAlign.CENTER);
		txt.updateHitbox();
		txt.setPosition(x + (w - txt.width) * 0.5, y + (h - txt.height) * 0.5);
		txt.scrollFactor.set(0, 0);
		txt.cameras = [cam];
		FlxG.state.add(txt);

		btns.push({code: code, x: x, y: y, w: w, h: h, spr: spr, txt: txt});
	}

	static function build():Void
	{
		if (FlxG.state == null) return;
		if (owner == FlxG.state && cam != null && btns.length > 0) return;

		teardown();

		cam = new FlxCamera();
		cam.bgColor = 0x00000000;
		FlxG.cameras.add(cam, false);
		FakeWindow.registerExemptCamera(cam);

		btns = [];
		// 十字键在左下，A/B 在右下，避开中间的谱面区
		addBtn(FlxKey.UP, 178, 372, "▲");
		addBtn(FlxKey.DOWN, 178, 604, "▼");
		addBtn(FlxKey.LEFT, 42, 488, "◀");
		addBtn(FlxKey.RIGHT, 314, 488, "▶");
		addBtn(FlxKey.ENTER, 1078, 512, "A", true);
		addBtn(FlxKey.ESCAPE, 900, 604, "B", true);

		owner = FlxG.state;
	}

	static function teardown():Void
	{
		for (b in btns)
		{
			if (b == null) continue;
			if (b.spr != null)
			{
				if (FlxG.state != null) FlxG.state.remove(b.spr, true);
				b.spr.destroy();
			}
			if (b.txt != null)
			{
				if (FlxG.state != null) FlxG.state.remove(b.txt, true);
				b.txt.destroy();
			}
		}
		btns = [];
		if (cam != null)
		{
			FlxG.cameras.remove(cam);
			cam = null;
		}
		owner = null;
		touchToKey = new Map();
		keyTouch = new Map();
	}

	static function updateMode():Void
	{
		var m:Int = MODE_OFF;

		final st = FlxG.state;
		if (st != null && st.subState != null)
		{
			final cn:String = Type.getClassName(Type.getClass(st.subState));
			if (cn != null && cn.indexOf('PauseSubState') != -1) m = MODE_PAUSE;
		}
		if (m == MODE_OFF && selecting) m = MODE_SELECT;

		if (m != mode)
		{
			// 从演奏切进来时，先把演奏那套还按着的键放掉，避免「歌还在响、键卡住」
			#if mobile
			if (mode == MODE_OFF && m != MODE_OFF) MobileKeyBridge.releaseAllHeld();
			#end
			mode = m;
			if (m == MODE_OFF) releaseAllKeys();
		}
	}

	static function applyVisibility():Void
	{
		for (b in btns)
		{
			var vis = false;
			if (mode == MODE_SELECT) vis = (b.code == FlxKey.LEFT || b.code == FlxKey.RIGHT || b.code == FlxKey.ENTER);
			else if (mode == MODE_PAUSE) vis = (b.code == FlxKey.UP || b.code == FlxKey.DOWN || b.code == FlxKey.ENTER || b.code == FlxKey.ESCAPE);
			if (b.spr != null) b.spr.visible = vis;
			if (b.txt != null) b.txt.visible = vis;
		}
	}

	static function press(code:Int):Void
	{
		var input:Dynamic = @:privateAccess FlxG.keys._keyListMap.get(code);
		if (input == null) return;
		// 只调 press()，不要动 last：preUpdate 之后同一帧就会跑 FlxG.inputs.update()，
		// 手动把 last 设成 JUST_PRESSED 会让它在那一帧里被降成 PRESSED，justPressed 永远读不到。
		input.press();
	}

	static function release(code:Int):Void
	{
		var input:Dynamic = @:privateAccess FlxG.keys._keyListMap.get(code);
		if (input == null) return;
		input.release();
	}

	static function releaseTouch(touchId:Int):Void
	{
		if (!touchToKey.exists(touchId)) return;
		final code = touchToKey.get(touchId);
		touchToKey.remove(touchId);

		var stillHeld = false;
		for (t in touchToKey.keys())
			if (touchToKey.get(t) == code) stillHeld = true;

		if (!stillHeld)
		{
			keyTouch.remove(code);
			release(code);
		}
	}

	static function releaseAllKeys():Void
	{
		final ids:Array<Int> = [for (k in touchToKey.keys()) k];
		for (t in ids)
			releaseTouch(t);
		touchToKey = new Map();
		keyTouch = new Map();
	}

	/**
	 * 每帧调一次。返回 true = 本帧按键由 SimplePad 接管，调用方不要再走 pad 那套。
	 */
	public static function sync():Bool
	{
		updateMode();

		if (mode == MODE_OFF)
		{
			for (b in btns)
			{
				if (b.spr != null) b.spr.visible = false;
				if (b.txt != null) b.txt.visible = false;
			}
			if (btns.length > 0 && owner != FlxG.state) teardown();
			return false;
		}

		build();
		if (cam == null || btns.length == 0) return false;
		applyVisibility();

		// 子状态自己那套 pad 会被画在同一块屏幕上，藏掉，避免两层按钮叠在一起
		final st = FlxG.state;
		if (mode == MODE_PAUSE && st != null && st.subState != null && Std.isOfType(st.subState, funkin.backend.MusicBeatSubstate))
		{
			final mbs:funkin.backend.MusicBeatSubstate = cast st.subState;
			if (mbs.virtualPad != null && mbs.virtualPad.visible) mbs.virtualPad.visible = false;
		}

		final stW:Float = (FlxG.stage != null && FlxG.stage.stageWidth > 0) ? FlxG.stage.stageWidth : FlxG.width;
		final stH:Float = (FlxG.stage != null && FlxG.stage.stageHeight > 0) ? FlxG.stage.stageHeight : FlxG.height;
		final kx:Float = FlxG.width / stW;
		final ky:Float = FlxG.height / stH;

		for (touch in FlxG.touches.justReleased())
			releaseTouch(touch.touchPointID);

		for (touch in FlxG.touches.justStarted())
		{
			if (touchToKey.exists(touch.touchPointID)) continue;

			final sx:Float = touch.screenX * kx;
			final sy:Float = touch.screenY * ky;

			for (b in btns)
			{
				if (b.spr == null || !b.spr.visible) continue;
				if (sx < b.x || sx > b.x + b.w || sy < b.y || sy > b.y + b.h) continue;

				touchToKey.set(touch.touchPointID, b.code);

				if (!keyTouch.exists(b.code))
				{
					final now:Float = FlxG.game.ticks / 1000;
					if (lastPress.exists(b.code) && now - lastPress.get(b.code) < GUARD) break;
					lastPress.set(b.code, now);
					keyTouch.set(b.code, touch.touchPointID);
					press(b.code);
				}
				break;
			}
		}

		return true;
	}
}

private typedef PBtn =
{
	var code:FlxKey;
	var x:Int;
	var y:Int;
	var w:Int;
	var h:Int;
	var spr:FlxSprite;
	var txt:FlxText;
}
#end
