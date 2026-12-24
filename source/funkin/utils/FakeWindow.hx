package funkin.utils;

#if (android || ios)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;

import funkin.backend.FunkinRatioScaleMode;
import flixel.util.FlxColor;
import openfl.Lib;
import openfl.events.Event;

/**
 * 手机版「假窗口」。
 *
 * 桌面端模组（如 `songs/suki/window.hx`）会真去改操作系统窗口的位置/大小/透明度。
 * 手机上没有可移动窗口，于是这里把**游戏画面**当成一个窗口来变换。
 *
 * 实现方式是缩放/平移**内容相机**，而不是缩放整个 FlxG.game：
 *  - 缩放 FlxG.game 会连带把触控坐标一起改掉，按键就按不准了（上一版就是这个毛病）；
 *  - 改成只动内容相机后，`hitbox`、十字键、暂停键所在的相机保持原尺寸，玩家按得到；
 *  - 窗口永远**居中**，四周由一层全屏黑色相机铺底，不会再露灰边；
 *  - 切状态/出歌自动还原，不会把窗口样子带回 Freeplay。
 *
 * 数据来源：脚本直接写 `FlxG.stage.window.width/height`，这些值在 lime 侧是纯 Haxe
 * 字段（安卓后端不会真的改窗口），所以能原样读到；透明度因为 lime 走后端 getter
 * 读不回来，改由 `WindowUtil.set_opacity` 记到 `FakeWindow.alpha`。
 */
class FakeWindow
{
	/** 假窗口透明度，由 WindowUtil.set_opacity 写入。 */
	public static var alpha:Float = 1;

	/** 是否已挂上每帧刷新。 */
	public static var inited(default, null):Bool = false;

	/** 不参与缩放的相机（触控按键所在的相机）。 */
	static var exempt:Array<FlxCamera> = [];

	/** 每个内容相机被我们改之前的原始参数。 */
	static var state:Map<FlxCamera, CamState> = new Map();

	/** 全屏黑底，避免缩小后四周露出上一帧/灰边。 */
	static var backdrop:FlxCamera = null;

	/** 上一帧生效的缩放。 */
	static var currentScale:Float = 1;

	/** 引擎启动时用的比例模式，模组改掉 scaleMode 后用它还原。 */
	static var savedScaleMode:BaseScaleMode = null;

	public static function init():Void
	{
		if (inited) return;
		inited = true;
		if (Lib.current == null || Lib.current.stage == null) return;

		if (Std.isOfType(FlxG.scaleMode, FunkinRatioScaleMode)) savedScaleMode = FlxG.scaleMode;

		Lib.current.stage.addEventListener(Event.ENTER_FRAME, _ -> apply());

		// 出歌/换状态一律还原，避免窗口样子被带回其它界面
		FlxG.signals.preStateSwitch.add(reset);
	}

	/** 注册一个「不要跟着缩小」的相机（hitbox / 十字键 / 暂停键）。 */
	public static function registerExemptCamera(cam:FlxCamera):Void
	{
		if (cam == null || exempt.indexOf(cam) != -1) return;
		exempt.push(cam);
	}

	/**
	 * 模组的 `window.hx` 会把 scaleMode 换成 PixelPerfectScaleMode：那会把整块画布
	 * 缩成一个整数倍的小方块，画布外面露出系统底色（灰边），HUD 相机也会被裁掉
	 * （箭头看不见）。手机上始终用引擎自己的比例模式。
	 */
	static function forceRatioScaleMode():Void
	{
		if (Std.isOfType(FlxG.scaleMode, FunkinRatioScaleMode)) return;
		FlxG.scaleMode = (savedScaleMode != null) ? savedScaleMode : new FunkinRatioScaleMode();
	}

	/** 还原成铺满屏幕（等价于桌面端窗口回到初始大小）。 */
	public static function reset():Void
	{
		alpha = 1;
		currentScale = 1;

		forceRatioScaleMode();

		if (FlxG.game != null) FlxG.game.alpha = 1;

		restoreAllCameras();

		final win = FlxG.stage.window;
		if (win == null) return;

		final bounds = win.display.bounds;
		@:privateAccess
		{
			win.__width = Std.int(bounds.width > 0 ? bounds.width : win.width);
			win.__height = Std.int(bounds.height > 0 ? bounds.height : win.height);
			win.__x = 0;
			win.__y = 0;
		}
	}

	/** 把「想要的窗口几何」投射到内容相机上。 */
	public static function apply():Void
	{
		if (FlxG.game == null) return;

		final stage = (Lib.current != null) ? Lib.current.stage : null;
		if (stage == null) return;

		final win = FlxG.stage.window;
		if (win == null) return;

		final bounds = win.display.bounds;
		final dispW = bounds.width > 0 ? bounds.width : stage.stageWidth;
		final dispH = bounds.height > 0 ? bounds.height : stage.stageHeight;
		if (dispW <= 0 || dispH <= 0) return;

		// 脚本可能还没写过尺寸，这时按满屏算
		final w = win.width > 0 ? win.width : dispW;
		final h = win.height > 0 ? win.height : dispH;

		forceRatioScaleMode();

		var s = Math.min(w / dispW, h / dispH);
		if (s > 1) s = 1;
		if (s > 0.995) s = 1;

		// 手机上窗口缩得再小，音符和判定区就按不到了；0.8 是还能连按的下限
		if (s < 0.8) s = 0.8;

		FlxG.game.alpha = alpha < 0 ? 0 : (alpha > 1 ? 1 : alpha);

		if (s == 1)
		{
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			return;
		}

		ensureBackdrop();
		applyToCameras(s);
		currentScale = s;
	}

	static function ensureBackdrop():Void
	{
		if (backdrop != null)
		{
			if (FlxG.cameras.list.indexOf(backdrop) == -1) FlxG.cameras.insert(backdrop, 0, false);
			return;
		}

		backdrop = new FlxCamera(0, 0, FlxG.width, FlxG.height);
		backdrop.bgColor = FlxColor.BLACK;
		FlxG.cameras.insert(backdrop, 0, false);
	}

	static function applyToCameras(s:Float):Void
	{
		final list = FlxG.cameras.list;
		final ox = (FlxG.width - FlxG.width * s) * 0.5;
		final oy = (FlxG.height - FlxG.height * s) * 0.5;

		for (cam in list.copy())
		{
			if (cam == null || cam == backdrop) continue;
			if (exempt.indexOf(cam) != -1) continue;

			var st = state.get(cam);
			if (st == null)
			{
				st = {
					baseW: cam.width,
					baseH: cam.height,
					baseZ: cam.zoom,
					baseX: cam.x,
					baseY: cam.y,
					appliedW: cam.width,
					appliedH: cam.height,
					appliedZ: cam.zoom,
					s: 1
				};
				state.set(cam, st);
			}

			// 模组自己可能改了 zoom / 尺寸（FNF 的 camZooming 每拍都会改），先还原成「模组想要的值」
			if (Math.abs(cam.zoom - st.appliedZ) > 0.0001) st.baseZ = cam.zoom / st.s;
			if (cam.width != st.appliedW) st.baseW = cam.width / st.s;
			if (cam.height != st.appliedH) st.baseH = cam.height / st.s;

			final newZ = st.baseZ * s;
			final newW = Math.round(st.baseW * s);
			final newH = Math.round(st.baseH * s);

			if (Math.abs(cam.zoom - newZ) > 0.0001) cam.zoom = newZ;
			if (cam.width != newW) cam.width = newW;
			if (cam.height != newH) cam.height = newH;
			if (cam.x != ox) cam.x = ox;
			if (cam.y != oy) cam.y = oy;

			st.s = s;
			st.appliedZ = newZ;
			st.appliedW = newW;
			st.appliedH = newH;
		}
	}

	static function restoreAllCameras():Void
	{
		if (state == null) return;

		for (cam in state.keys())
		{
			final st = state.get(cam);
			if (cam == null || st == null) continue;

			cam.zoom = st.baseZ;
			cam.width = Math.round(st.baseW);
			cam.height = Math.round(st.baseH);
			cam.x = st.baseX;
			cam.y = st.baseY;
		}

		state.clear();
		exempt = exempt.filter(cam -> cam != null && FlxG.cameras.list.indexOf(cam) != -1);
	}
}

private typedef CamState =
{
	var baseW:Float;
	var baseH:Float;
	var baseZ:Float;
	var baseX:Float;
	var baseY:Float;
	var appliedW:Int;
	var appliedH:Int;
	var appliedZ:Float;
	var s:Float;
}
#end
