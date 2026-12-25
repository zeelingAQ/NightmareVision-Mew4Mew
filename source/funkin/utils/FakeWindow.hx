package funkin.utils;

#if (android || ios || fakewindow)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;

import funkin.backend.FunkinRatioScaleMode;
import flixel.util.FlxColor;
import flixel.util.FlxDestroyUtil;
import openfl.Lib;
import lime.ui.Window;
import openfl.events.Event;

/**
 * 手机版「假窗口」。
 *
 * 桌面端模组（如 `songs/suki/window.hx`）会真去改操作系统窗口的位置/大小/透明度。
 * 手机上没有可移动窗口，于是这里把**游戏画面**当成一个窗口来变换。
 *
 * 三条铁律（都是踩过坑换来的）：
 *  1. 每帧把**真实窗口**强制恢复成全屏。脚本写 `FlxG.stage.window.width/height` 时
 *     安卓后端会真的去缩小画布，画布一缩小：画面被挤到左上角、四周露出系统底色（灰边）、
 *     相机再缩放一次就变成二次缩放（箭头被裁出视口）。所以真实窗口永远保持满屏。
 *  2. 只缩放**内容相机**，触控按键所在的相机（hitbox / 十字键 / 暂停键）豁免，
 *     按键保持原尺寸、按得到；缩放整块 `FlxG.game` 会把触控坐标一起改掉。
 *  3. 不想让模组把 `scaleMode` 换成 `PixelPerfectScaleMode`（画布会被切成小方块）。
 *
 * 窗口位置：脚本写的 `window.x/y` 会翻译成画面偏移（以进曲时的位置为基准，先居中，
 * 再叠加脚本给的位移），并且夹在屏幕内，不会再贴在左上角。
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

	/** 全屏黑底，避免缩小后四周露出上一帧/系统底色。 */
	static var backdrop:FlxCamera = null;

	/** 上一帧生效的缩放。 */
	static var currentScale:Float = 1;

	/** 引擎启动时用的比例模式，模组改掉 scaleMode 后用它还原。 */
	static var savedScaleMode:BaseScaleMode = null;

	/** 脚本想要的窗口几何（脚本每帧写，我们读到后立刻把真实窗口压回全屏）。 */
	static var wantW:Float = 0;
	static var wantH:Float = 0;
	static var wantX:Float = 0;
	static var wantY:Float = 0;

	/** 启动时的满屏尺寸。安卓上脚本一写 window.width 画布就真的缩了，必须照这个值压回去。 */
	static var fullW:Int = 0;
	static var fullH:Int = 0;

	/** 有没有任何脚本在驱动窗口演出（每帧 setWindowPosition / set_opacity 就算）。 */
	public static var externalWindowScript:Bool = false;

	/** 有没有真的从窗口对象上读到过脚本想要的尺寸。 */
	static var forcing:Bool = false;

	static var hasWantSize:Bool = false;

	/** 脚本有没有真的设过窗口位置（没设就别平移，否则会被「居中 x」的默认值带偏）。 */
	static var hasWantX:Bool = false;
	static var hasWantY:Bool = false;

	/** 进曲时的窗口位置，作为「居中」的基准，之后的位移都相对它算。 */
	static var baseX:Float = 0;
	static var baseY:Float = 0;
	static var hasBase:Bool = false;

	public static function init():Void
	{
		if (inited) return;
		inited = true;
		if (Lib.current == null || Lib.current.stage == null) return;

		if (Std.isOfType(FlxG.scaleMode, FunkinRatioScaleMode)) savedScaleMode = FlxG.scaleMode;

		// 记下「满屏」到底多大：之后一律压回这个尺寸。绝不能拿 win.display.bounds 当目标，
		// 因为窗口被缩小后 bounds 也跟着变小，等于拿小尺寸压小尺寸，画布一直在小尺寸上。
		final win = FlxG.stage.window;
		if (win != null)
		{
			fullW = Std.int(win.width);
			fullH = Std.int(win.height);
		}
		if (fullW <= 0) fullW = Std.int(FlxG.stage.stageWidth);
		if (fullH <= 0) fullH = Std.int(FlxG.stage.stageHeight);

		// 窗口外要黑，不要 flixel 默认的深灰（那就是灰边的来源）
		FlxG.cameras.bgColor = FlxColor.BLACK;

		// 【关键】把「真实窗口」这条路彻底掐掉。
		// 模组的 window.hx 是给桌面写的：它每帧 `FlxG.stage.window.width = ...`，
		// 安卓后端会真的去 resize 画布，然后派发 Event.RESIZE，引擎再跟着重排相机缓冲区。
		// 一秒钟 60 次 resize + 60 次相机重建 = 卡成幻灯片，而且我们每帧再压回满屏，
		// 两套窗口逻辑互相打架，灰边也是这么闪出来的。
		// 所以在最高优先级拦下 resize 事件：先把尺寸压回满屏，再 stopImmediatePropagation，
		// 让引擎**认为**画面尺寸从来没变过。手机端只有假窗口（相机缩放）这一套。
		Lib.current.stage.addEventListener(Event.RESIZE, onStageResize, false, 1000);

		// 之前同时挂了 stage 的 ENTER_FRAME 和 postUpdate，等于每帧把整套相机遍历两遍、
		// 还多读两轮 window 的 width/height/x/y（lime 的 getter 会走 display bounds）。
		// postUpdate 本来就在 state 更新之后、渲染之前，一次就够。
		FlxG.signals.postUpdate.add(apply);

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

	/**
	 * stage 收到 RESIZE：说明有东西动了真实窗口。压回满屏并吞掉事件，
	 * 引擎那边就不会重排画布/重建相机（手机上画面尺寸永远等于屏幕）。
	 */
	static function onStageResize(e:openfl.events.Event):Void
	{
		// 先记下脚本「想」要多大，再压回去——否则压回之后 apply() 读到的永远是满屏，
		// 假窗口就再也不会缩了
		final win = FlxG.stage.window;
		if (win != null)
		{
			final rw = win.width;
			final rh = win.height;
			if (rw > 0) wantW = rw;
			if (rh > 0) wantH = rh;
		}

		forceFullWindow();

		if (e != null)
		{
			e.stopImmediatePropagation();
			e.stopPropagation();
		}
	}

	/** 把真实窗口压回满屏（安卓上这就是「别让画布变小」）。 */
	static function forceFullWindow():Void
	{
		final win = FlxG.stage.window;
		if (win == null) return;

		// 第一次进来（还没记满屏尺寸）就用当前尺寸兜底，之后一直用记录值
		if (fullW <= 0) fullW = Std.int(win.width);
		if (fullH <= 0) fullH = Std.int(win.height);

		final w = (fullW > 0) ? fullW : Std.int(win.width);
		final h = (fullH > 0) ? fullH : Std.int(win.height);
		if (w <= 0 || h <= 0) return;

		// 钩子装好之后原生窗口压根不会被改，这里只守住 fullscreen 这一项。
		if (hookInstalled)
		{
			if (!win.fullscreen) win.fullscreen = true;
			return;
		}

		// 脚本会每帧写 `fullscreen = false`（桌面版就是靠这个把窗口变成可拖的小窗）。
		// 手机上这句一执行，应用就真的退出全屏：系统重新布局、画面缩到一角、四周全是黑边，
		// 看起来就是「什么都看不见」。所以这里每帧强制拉回全屏。
		if (!win.fullscreen) win.fullscreen = true;

		@:privateAccess
		{
			// 压回之前先把「脚本想要多大、想放哪」记下来。
			// 不记的话压回之后 apply() 读到的永远是满屏，假窗口就再也不会缩。
			if (win.__width > 0 && win.__width != w)
			{
				wantW = win.__width;
				hasWantSize = true;
			}
			if (win.__height > 0 && win.__height != h)
			{
				wantH = win.__height;
				hasWantSize = true;
			}
			if (win.__x != 0)
			{
				wantX = win.__x;
				hasWantX = true;
			}
			if (win.__y != 0)
			{
				wantY = win.__y;
				hasWantY = true;
			}

		}

		// 关键：必须走 public setter，lime 才会真的调到 native 层把窗口改回去。
		// 直接写 __width/__height/__x/__y 只是改 Haxe 对象里的几个数字，原生窗口
		// 仍然保持脚本给的小尺寸和偏移 —— 于是 GL 视口只有 1804x1080 还整体偏了，
		// 而 RESIZE 已经被我们吞掉、Flixel 仍按整屏渲染，屏幕边沿露出的那块就是灰边。
		if (forcing) return;
		forcing = true;
		if (win.width != w) win.width = w;
		if (win.height != h) win.height = h;
		if (win.x != 0) win.x = 0;
		if (win.y != 0) win.y = 0;
		forcing = false;
	}

	/** 还原成铺满屏幕（等价于桌面端窗口回到初始大小）。 */
	public static function reset():Void
	{
		alpha = 1;
		currentScale = 1;
		wantW = 0;
		wantH = 0;
		wantX = 0;
		wantY = 0;
		hasBase = false;
		hasWantX = false;
		hasWantY = false;
		hasWantSize = false;
		externalWindowScript = false;

		forceRatioScaleMode();
		forceFullWindow();

		if (FlxG.game != null) FlxG.game.alpha = 1;

		restoreAllCameras();
		removeBackdrop();
	}

	/** 已经给 lime 的 Window 装过尺寸/位置钩子。 */
	static var hookInstalled:Bool = false;

	/**
	 * 让 lime 的 Window 在 Android 上根本不去改原生窗口。
	 * 脚本（suki/window.hx）每帧写 `window.width/height/x/y`，原本会真的调 native 把
	 * surface 缩小并挪位，屏幕边沿露出窗口外面的东西 —— 那条灰边就是这么来的。
	 * 这里把写入变成「只记下来给假窗口用」，原生窗口一次都不动。
	 */
	public static function installGeometryHook():Void
	{
		#if (android || ios)
		if (hookInstalled || FlxG.stage == null || FlxG.stage.window == null) return;
		var win = FlxG.stage.window;
		@:privateAccess
		{
			Window.geometryHook = {
				resize: function(w:Int, h:Int)
				{
					if (w > 0)
					{
						wantW = w;
						hasWantSize = true;
					}
					if (h > 0)
					{
						wantH = h;
						hasWantSize = true;
					}
					externalWindowScript = true;
				},
				move: function(x:Int, y:Int)
				{
					wantX = x;
					wantY = y;
					hasWantX = true;
					hasWantY = true;
					externalWindowScript = true;
				}
			};
		}
		hookInstalled = true;
		#end
	}

	/** 把「想要的窗口几何」投射到相机上。 */
	public static function apply():Void
	{
		installGeometryHook();

		if (FlxG.game == null) return;

		final stage = (Lib.current != null) ? Lib.current.stage : null;
		if (stage == null) return;

		final win = FlxG.stage.window;
		if (win == null) return;

		final dispW = (fullW > 0) ? fullW : Std.int(stage.stageWidth);
		final dispH = (fullH > 0) ? fullH : Std.int(stage.stageHeight);
		if (dispW <= 0 || dispH <= 0) return;

		// ① 把真实窗口压回满屏（脚本这一帧想写成什么样，由 forceFullWindow 在压回前记下）
		forceFullWindow();
		forceRatioScaleMode();

		// ② 缩放：以满屏为 1。下限 0.45，再小画面和箭头都看不清了。
		if (wantW <= 0)
		{
			// 有脚本在做窗口演出、却一帧都没从窗口对象上读到尺寸时（有的后端会把 resize 吞掉），
			// 退回到模组 window.hx 的默认比例：屏宽 / 1.33 ≈ 0.75。总比完全不缩强。
			if (externalWindowScript)
			{
				wantW = Std.int(dispW * 0.75);
				wantH = Std.int(dispH * 0.75);
			}
			else
			{
				wantW = dispW;
				wantH = dispH;
			}
		}
		var s = Math.min(wantW / dispW, wantH / dispH);
		if (!Math.isFinite(s)) s = 1;
		if (s > 1) s = 1;

		// 模组用 `get_windowWidth() / 1.33` 算默认窗口宽，手机上现在给的是手机屏宽，
		// 算出来就是屏宽的 3/4（≈0.75），跟桌面观感一致。只封顶到 0.80，防止某些段落写满屏。
		if (s > 0.80) s = 0.80;
		if (s > 0.995) s = 1;
		// 缩放下限：再小箭头和判定就点不准了
		if (s < 0.60) s = 0.60;

		// 暂停/选项子状态打开时不要缩：那些菜单按全屏排的，一缩小字就挤成一团看不清
		if (FlxG.state != null && FlxG.state.subState != null)
		{
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			removeBackdrop();
			return;
		}

		// 窗口透明度在手机上没有等价物，一律按完全显示处理
		final a = 1.0;

		if (s == 1)
		{
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			// 不缩的时候不需要那层全屏黑底，撤掉省一次整屏绘制
			removeBackdrop();
			FlxG.cameras.bgColor = 0xFF000000;
			return;
		}

		// ③ 位置：居中由 applyToCameras 里的 x/y 偏移保证（Flixel 的 zoom 锚在视口左上角），
		//    这里只算出脚本给的窗口位移（相对进曲时的位置），并夹在屏幕内。
		if (!hasBase)
		{
			hasBase = true;
			baseX = wantX;
			baseY = wantY;
		}

		// 窗口位置：脚本里的 x/y 是「窗口左上角的屏幕坐标」，居中值不是 0。
		// 所以先减掉居中位置，剩下的才是真正的位移；这个位移**不做裁剪**，
		// Suki 有几次故意把窗口甩出屏幕的设计（104/544/664 拍），夹住就会卡在边缘。
		final kx = FlxG.width / dispW;
		final ky = FlxG.height / dispH;

		final centerX = (dispW - wantW) * 0.5;
		final centerY = (dispH - wantH) * 0.5;

		final ox:Float = hasWantX ? (wantX - centerX) * kx : 0;
		final oy:Float = hasWantY ? (wantY - centerY) * ky : 0;

		// 视口外的底色用纯黑，别用相机背幕——那层灰就是用户看到的「灰边」。
		FlxG.cameras.bgColor = 0xFF000000;
		if (Lib.current != null && Lib.current.stage != null && Lib.current.stage.color != 0xFF000000)
			Lib.current.stage.color = 0xFF000000;

		applyToCameras(s, ox, oy, a);
		currentScale = s;
	}

	static function removeBackdrop():Void
	{
		if (backdrop == null) return;
		if (backdrop.exists && FlxG.cameras.list.indexOf(backdrop) != -1) FlxG.cameras.remove(backdrop);
		backdrop = FlxDestroyUtil.destroy(backdrop);
		backdrop = null;
	}

	static function ensureBackdrop():Void
	{
		// 换状态时 flixel 会把所有相机销毁，引用必须重建，否则就是在用一个死相机
		if (backdrop != null && (!backdrop.exists || FlxG.cameras.list.indexOf(backdrop) == -1))
			backdrop = null;

		if (backdrop != null)
		{
			backdrop.width = FlxG.width;
			backdrop.height = FlxG.height;
			backdrop.x = 0;
			backdrop.y = 0;
			backdrop.zoom = 1;
			backdrop.alpha = 1;
			return;
		}

		backdrop = new FlxCamera(0, 0, FlxG.width, FlxG.height);
		backdrop.bgColor = FlxColor.BLACK;
		backdrop.zoom = 1;
		backdrop.alpha = 1;
		FlxG.cameras.insert(backdrop, 0, false);
	}

	/**
	 * 只改 `zoom` 与 `x/y`，**不动视口大小**。
	 * 之前同时缩了 width/height 和 zoom，等于缩两次：画面变很小、只占屏幕一角（看着像贴左上），
	 * 周围露底色。现在视口永远满屏，内容以屏幕中心缩小，四周是黑 backdrop。
	 */
	static function applyToCameras(s:Float, ox:Float, oy:Float, a:Float):Void
	{
		// 直接遍历，不每帧 copy：每秒 60 次数组分配在手机上也是白给 GC 的活
		final list = FlxG.cameras.list;

		for (cam in list)
		{
			if (cam == null || !cam.exists) continue;
			if (cam == backdrop) continue;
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
					appliedW: Std.int(cam.width),
					appliedH: Std.int(cam.height),
					appliedZ: cam.zoom,
					baseA: cam.alpha,
					s: 1
				};
				state.set(cam, st);

			}

			// 模组自己可能改了 zoom（FNF 每拍的 camZooming 都会改），先还原成「模组想要的值」
			if (Math.abs(cam.zoom - st.appliedZ) > 0.0001) st.baseZ = cam.zoom / st.s;

			final newZ = st.baseZ * s;
			if (Math.abs(cam.zoom - newZ) > 0.0001) cam.zoom = newZ;

			// zoom 的锚点是相机视口的左上角，不是中心。视口仍按满屏算（不动 width/height），
			// 所以把 x/y 顶到 (屏宽 - 屏宽*s)/2 上，画面才会真正居中；否则内容贴左上、
			// 右下露出背景（用户看到的那圈灰边就是这么来的）。
			final cx = st.baseX + (cam.width - cam.width * s) * 0.5 + ox;
			final cy = st.baseY + (cam.height - cam.height * s) * 0.5 + oy;
			if (Math.abs(cam.x - cx) > 0.5) cam.x = cx;
			if (Math.abs(cam.y - cy) > 0.5) cam.y = cy;

			// 相机的 alpha 一律不碰：Suki 自己会用 camHUD.alpha = 0 / tween 到 1 做隐藏演出，
			// 我们每帧复位就会把它的演出顶掉；窗口透明度（setWindowAlpha）也不该映射到画面上。

			st.s = s;
			st.appliedZ = newZ;
			st.appliedW = Std.int(cam.width);
			st.appliedH = Std.int(cam.height);
		}
	}

	static function restoreAllCameras():Void
	{
		if (state == null) return;

		for (cam in state.keys())
		{
			final st = state.get(cam);
			if (cam == null || st == null) continue;

			// 已经不在相机列表里的（换状态时被销毁的）绝对不能再碰，碰了就是闪退
			if (!cam.exists || FlxG.cameras.list.indexOf(cam) == -1) continue;

			cam.zoom = st.baseZ;
			cam.x = st.baseX;
			cam.y = st.baseY;
			cam.alpha = st.baseA;
		}

		state.clear();
		exempt = exempt.filter(cam -> cam != null && cam.exists && FlxG.cameras.list.indexOf(cam) != -1);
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
	var s:Float;
}
#end
