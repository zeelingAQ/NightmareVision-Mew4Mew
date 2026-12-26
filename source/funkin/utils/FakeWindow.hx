package funkin.utils;

#if (android || ios)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;

import funkin.backend.FunkinRatioScaleMode;
import flixel.util.FlxColor;
import openfl.Lib;
import openfl.events.Event;
import lime.ui.Window;

/**
 * 手机版「假窗口」。基准是用户验收过的那一版（1cc618d）：**视口和 zoom 一起缩**。
 *
 * 那一版的铁律：
 *  1. 真实窗口永远满屏。脚本写 window.width/height 时安卓后端会真的缩小画布，
 *     画布一缩：画面挤到左上角、四周露出系统底色（灰边）、相机再缩一次变成二次缩放。
 *  2. 只缩内容相机；触控按键、判定区、暂停/选人界面所在的相机一个都不能碰。
 *  3. 别让模组把 scaleMode 换成 PixelPerfectScaleMode。
 *
 * 这一版只做三件事的改动，全部是踩过的坑：
 *  - 数据源：模组对原生窗口的写入在入口被拦下、记成 wantW/wantH/wantX/wantY，不再真写，
 *    所以不会有灰边。**hook 在 init() 里就装**，不能等 apply —— 以前 apply 一开头就
 *    看 externalWindowScript 提前 return，而那个标志只能由 hook 装上之后置位，
 *    两边互相等，整条链原地锁死，改什么都像没改。
 *  - 位置：以窗口矩形中心对齐（v1 是拿左上角落点做减法，所以偏左上）。
 *  - 白名单：只有内容相机（FlxG.camera）跟着缩；camHUD/camOther 免缩但跟着位移；
 *    其它相机（hitbox / 虚拟键 / 暂停 / 选人）一律不碰。
 */
class FakeWindow
{
	/** 假窗口透明度，由 WindowUtil.set_opacity 写入。 */
	public static var alpha:Float = 1;

	/** 有模组脚本在驱动窗口。 */
	public static var externalWindowScript:Bool = false;

	/** 是否已挂上每帧刷新。 */
	public static var inited(default, null):Bool = false;

	/** 完全不碰的相机。 */
	static var exempt:Array<FlxCamera> = [];

	/** 免缩放、但要跟着窗口一起位移的相机（camHUD / camOther）。 */
	static var follow:Array<FlxCamera> = [];

	/** 不参与「窗口透明度」的相机（虚拟按键）。 */
	static var alphaExempt:Array<FlxCamera> = [];

	/** 每个相机被我们改之前的原始参数。 */
	static var state:Map<FlxCamera, CamState> = new Map();

	/** 全屏黑底。 */
	static var backdrop:FlxCamera = null;

	/** 上一帧生效的缩放。 */
	static var currentScale:Float = 1;

	/** 一次性定位用的状态串：只在暂停界面显示，不常驻屏幕。定位完可以整段删掉。 */
	public static var diag:String = '';
	static var diagTick:Int = 0;

	/** 引擎启动时用的比例模式，模组改掉 scaleMode 后用它还原。 */
	static var savedScaleMode:BaseScaleMode = null;

	/** 脚本想要的窗口几何（被拦下来的写入记在这里）。 */
	static var wantW:Float = 0;
	static var wantH:Float = 0;
	static var wantX:Float = 0;
	static var wantY:Float = 0;

	/** 位移基准（进曲时脚本报的落点）。 */
	static var baseX:Float = 0;
	static var baseY:Float = 0;
	static var hasBase:Bool = false;

	static var hookInstalled:Bool = false;

	/**
	 * 模组脚本通过 WindowUtil 交过来的窗口尺寸。只记录，原生窗口一次都不动。
	 */
	public static function noteWindowSize(w:Int, h:Int):Void
	{
		externalWindowScript = true;
		if (w > 0) wantW = w;
		if (h > 0) wantH = h;
	}

	/** 同上，位置只记录。 */
	public static function noteWindowMove(x:Int, y:Int):Void
	{
		externalWindowScript = true;
		wantX = x;
		wantY = y;
	}

	/**
	 * 把模组对原生窗口的写入变成「只记录给假窗口用」。
	 * 必须在 init() 里就装上，不能等 apply —— 见文件头注释里的那条死锁。
	 */
	public static function installGeometryHook():Void
	{
		if (hookInstalled) return;
		hookInstalled = true;
		#if (android || ios)
		// lime 的 Window 本来没有这个字段，别用 @:privateAccess 硬写（编译期就要这个字段存在）。
		// 用反射挂上去：被 patch 过后端会读它，没读也无所谓 ——
		// 脚本走 WindowUtil.isMobile 分支时是直接调 noteWindowSize / noteWindowMove 的，那才是主通路。
		try
		{
			final win:Dynamic = (FlxG.stage != null) ? FlxG.stage.window : null;
			if (win != null)
			{
				Reflect.setField(win, 'geometryHook', {
					resize: function(w:Int, h:Int, byWidth:Bool, byHeight:Bool)
					{
						externalWindowScript = true;
						if (byWidth && w > 0) wantW = w;
						if (byHeight && h > 0) wantH = h;
					},
					move: function(x:Int, y:Int)
					{
						externalWindowScript = true;
						wantX = x;
						wantY = y;
					}
				});
			}
		}
		catch (e:Dynamic) {}
		#end
	}

	public static function init():Void
	{
		if (inited) return;
		// stage 还没建好就先退，不置 inited —— 由 PlayState / WindowUtil 稍后重入
		if (Lib.current == null || Lib.current.stage == null) return;
		inited = true;

		if (Std.isOfType(FlxG.scaleMode, FunkinRatioScaleMode)) savedScaleMode = FlxG.scaleMode;

		// hook 先装上，后面 apply 才有数据可用
		installGeometryHook();
		forceFullWindow();

		// state.update 之后、绘制之前 —— 早于 FlxCamera.update 的写法会被 follow 每帧覆盖回居中
		FlxG.signals.postUpdate.add(apply);
		FlxG.signals.postUpdate.add(forceFullWindow);
		FlxG.signals.preStateSwitch.add(reset);
	}

	/** 注册一个「完全不碰」的相机（hitbox / 十字键 / 暂停 / 选人）。 */
	public static function registerExemptCamera(cam:FlxCamera):Void
	{
		if (cam == null || exempt.indexOf(cam) != -1) return;
		exempt.push(cam);
	}

	/** 注册一个「免缩放、但跟着位移」的相机（camHUD / camOther）。 */
	public static function registerFollowCamera(cam:FlxCamera):Void
	{
		if (cam == null || follow.indexOf(cam) != -1) return;
		follow.push(cam);
	}

	/** 注册一个「不吃窗口透明度」的相机（虚拟按键）。 */
	public static function registerAlphaExemptCamera(cam:FlxCamera):Void
	{
		if (cam == null || alphaExempt.indexOf(cam) != -1) return;
		alphaExempt.push(cam);
	}

	static function forceRatioScaleMode():Void
	{
		if (Std.isOfType(FlxG.scaleMode, FunkinRatioScaleMode)) return;
		FlxG.scaleMode = (savedScaleMode != null) ? savedScaleMode : new FunkinRatioScaleMode();
	}

	/** 把真实窗口压回满屏。 */
	static function forceFullWindow():Void
	{
		final win = FlxG.stage.window;
		if (win == null) return;

		final bounds = win.display.bounds;
		final w = Std.int(bounds.width > 0 ? bounds.width : win.width);
		final h = Std.int(bounds.height > 0 ? bounds.height : win.height);
		if (w <= 0 || h <= 0) return;

		@:privateAccess
		{
			if (win.__width != w) win.__width = w;
			if (win.__height != h) win.__height = h;
			if (win.__x != 0) win.__x = 0;
			if (win.__y != 0) win.__y = 0;
		}
	}

	public static function reset():Void
	{
		alpha = 1;
		currentScale = 1;
		wantW = 0;
		wantH = 0;
		wantX = 0;
		wantY = 0;
		hasBase = false;

		forceRatioScaleMode();
		forceFullWindow();

		if (FlxG.game != null) FlxG.game.alpha = 1;

		restoreAllCameras();
	}

	/** 把「想要的窗口几何」投射到内容相机上。 */
	public static function apply():Void
	{
		if (FlxG.game == null) return;

		final stage = (Lib.current != null) ? Lib.current.stage : null;
		if (stage == null) return;

		final win = FlxG.stage.window;
		if (win == null) return;

		installGeometryHook();

		// 数据只认脚本给的几何。一条都没有 = 这个曲子不用假窗口，原样返回（不再当满屏去算）。
		if (!externalWindowScript || (wantW <= 0 && wantH <= 0))
		{
			diag = 'A 无脚本上报';
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			return;
		}

		// 暂停 / 死亡界面整屏还原：PauseSubState 的相机取自 CameraUtil.lastCamera，
		// 菜单和方向键全挂那一台，被缩就整块缩进去、按键和美术分家。
		if (FlxG.state != null && FlxG.state.subState != null)
		{
			final cn:String = Type.getClassName(Type.getClass(FlxG.state.subState));
			if (cn != null && (cn.indexOf('PauseSubState') != -1 || cn.indexOf('GameOverSubState') != -1))
			{
				diag = 'B 子状态';
				if (currentScale != 1)
				{
					restoreAllCameras();
					currentScale = 1;
				}
				return;
			}
		}

		forceFullWindow();
		forceRatioScaleMode();

		final bounds = win.display.bounds;
		final dispW = bounds.width > 0 ? bounds.width : stage.stageWidth;
		final dispH = bounds.height > 0 ? bounds.height : stage.stageHeight;
		if (dispW <= 0 || dispH <= 0) return;

		// 缩放：以满屏为 1，手机上下限 0.5（再小就按不到了）
		var ww:Float = wantW;
		var wh:Float = wantH;
		if (ww <= 0) ww = dispW;
		if (wh <= 0) wh = dispH;
		var s = Math.min(ww / dispW, wh / dispH);
		if (!Math.isFinite(s)) s = 1;
		if (s > 1) s = 1;
		if (s > 0.995) s = 1;
		if (s < 0.5) s = 0.5;

		final a = alpha < 0 ? 0 : (alpha > 1 ? 1 : alpha);

		if (s == 1)
		{
			diag = 'C 满屏';
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			return;
		}

		// 位置：窗口矩形中心对齐（v1 拿左上角做减法，所以偏左上）
		if (!hasBase)
		{
			hasBase = true;
			baseX = wantX;
			baseY = wantY;
		}

		final kx = FlxG.width / dispW;
		final ky = FlxG.height / dispH;
		final boxW = FlxG.width * s;
		final boxH = FlxG.height * s;

		var ox:Float = (FlxG.width - boxW) * 0.5;
		var oy:Float = (FlxG.height - boxH) * 0.5;
		if (wantW > 0 && wantH > 0 && dispW > 0 && dispH > 0)
		{
			// 模组报的是「窗口左上角 + 窗口尺寸」，单位是屏幕像素
			final pcx = (wantX + wantW * 0.5) * kx;
			final pcy = (wantY + wantH * 0.5) * ky;
			ox = pcx - boxW * 0.5;
			oy = pcy - boxH * 0.5;
			// 位移允许出屏（原版就是甩到屏幕外再滑回来），不夹
		}

		ensureBackdrop();
		applyToCameras(s, ox, oy, a);
		currentScale = s;

		if ((diagTick++ % 15) == 0)
		{
			final z:Float = (FlxG.camera != null) ? FlxG.camera.zoom : -1;
			diag = 'OK want=' + Std.int(wantW) + 'x' + Std.int(wantH)
				+ ' s=' + (Math.round(s * 1000) / 1000)
				+ ' ox=' + Std.int(ox) + ' oy=' + Std.int(oy)
				+ ' flx=' + FlxG.width + 'x' + FlxG.height
				+ ' cams=' + FlxG.cameras.list.length
				+ ' z=' + (Math.round(z * 1000) / 1000);
		}
	}

	static function ensureBackdrop():Void
	{
		if (backdrop != null)
		{
			if (FlxG.cameras.list.indexOf(backdrop) == -1) FlxG.cameras.insert(backdrop, 0, false);
			if (backdrop.width != FlxG.width) backdrop.width = FlxG.width;
			if (backdrop.height != FlxG.height) backdrop.height = FlxG.height;
			return;
		}

		backdrop = new FlxCamera(0, 0, FlxG.width, FlxG.height);
		backdrop.bgColor = FlxColor.BLACK;
		backdrop.zoom = 1;
		FlxG.cameras.insert(backdrop, 0, false);
	}

	/**
	 * v1 的做法：视口和 zoom 一起缩。这样内容真的是一个「窗口」，
	 * 露出来的部分由底部全屏黑相机填。
	 */
	static function applyToCameras(s:Float, ox:Float, oy:Float, a:Float):Void
	{
		final list = FlxG.cameras.list;

		for (cam in list.copy())
		{
			if (cam == null || cam == backdrop) continue;
			if (exempt.indexOf(cam) != -1) continue;

			final isContent = (cam == FlxG.camera);
			final isFollow = (follow.indexOf(cam) != -1);
			// 白名单：只有内容相机和指定的跟随相机参与，其余（hitbox / 虚拟键 / 暂停 / 选人）一律不碰
			if (!isContent && !isFollow) continue;

			final isAlphaExempt = alphaExempt.indexOf(cam) != -1;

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
					baseA: cam.alpha,
					baseBg: cam.bgColor,
					s: 1
				};
				state.set(cam, st);
			}

			// 模组自己改了 zoom / 尺寸（FNF 每拍的 camZooming），先还原成「模组想要的值」
			if (Math.abs(cam.zoom - st.appliedZ) > 0.0001) st.baseZ = cam.zoom / st.s;
			if (cam.width != st.appliedW) st.baseW = cam.width / st.s;
			if (cam.height != st.appliedH) st.baseH = cam.height / st.s;

			if (!isAlphaExempt)
			{
				final targetA = st.baseA * a;
				if (Math.abs(cam.alpha - targetA) > 0.001) cam.alpha = targetA;
			}

			if (!isContent)
			{
				// 免缩放，但跟着窗口位移（HUD 不跟着走会像没动）
				if (Math.abs(cam.x - ox) > 0.5) cam.x = ox;
				if (Math.abs(cam.y - oy) > 0.5) cam.y = oy;
				continue;
			}

			// 视口 + zoom 同步缩，和 v1 一致
			final newZ = st.baseZ * s;
			final newW = Math.round(st.baseW * s);
			final newH = Math.round(st.baseH * s);

			if (Math.abs(cam.zoom - newZ) > 0.0001) cam.zoom = newZ;
			if (cam.width != newW) cam.width = newW;
			if (cam.height != newH) cam.height = newH;
			if (cam.x != ox) cam.x = ox;
			if (cam.y != oy) cam.y = oy;
			if (cam.bgColor != 0x00000000) cam.bgColor = 0x00000000;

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
			cam.alpha = st.baseA;
			cam.bgColor = st.baseBg;
			// 再写一次位置：改视口会重算 render target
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
	var baseA:Float;
	var baseBg:FlxColor;
	var s:Float;
}
#end
