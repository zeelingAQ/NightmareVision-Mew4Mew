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

	/** 有模组脚本在驱动窗口（WindowUtil 置位）。 */
	public static var externalWindowScript:Bool = false;

	/** 是否已挂上每帧刷新。 */
	public static var inited(default, null):Bool = false;

	/** 不参与缩放/位移的相机（HUD、其它层、触控按键所在的相机）。 */
	static var exempt:Array<FlxCamera> = [];

	/** 免缩放、但要跟着窗口一起位移的相机（camHUD / camOther）。 */
	static var follow:Array<FlxCamera> = [];

	/**
	 * 不参与「窗口透明度」的相机（只有虚拟按键那几个）。
	 * 桌面端窗口整体透明时连 HUD 一起看不见，所以内容相机和 camHUD 都要跟着淡；
	 * 但手机上要是把虚拟键也淡掉，玩家就没法操作了。
	 */
	static var alphaExempt:Array<FlxCamera> = [];

	/** 每个内容相机被我们改之前的原始参数。 */
	static var state:Map<FlxCamera, CamState> = new Map();

	/** 全屏黑底，避免缩小后四周露出上一帧/系统底色。 */
	static var backdrop:FlxCamera = null;

	/** 上一帧生效的缩放。 */
	static var currentScale:Float = 1;

	/** 一次性定位用的状态串：只在暂停界面显示，不常驻屏幕。定位完可以整段删掉。 */
	public static var diag:String = '';
	static var diagTick:Int = 0;

	/** 引擎启动时用的比例模式，模组改掉 scaleMode 后用它还原。 */
	static var savedScaleMode:BaseScaleMode = null;

	/** 脚本想要的窗口几何（脚本每帧写，我们读到后立刻把真实窗口压回全屏）。 */
	static var wantW:Float = 0;
	static var wantH:Float = 0;
	static var wantX:Float = 0;
	static var wantY:Float = 0;

	/** 进曲时的窗口位置，作为「居中」的基准，之后的位移都相对它算。 */
	static var baseX:Float = 0;
	static var baseY:Float = 0;
	static var hasBase:Bool = false;

	/** 已经给 lime 的 Window 装过尺寸/位置钩子。 */
	static var hookInstalled:Bool = false;

	/**
	 * 模组脚本（suki/window.hx 的安卓线）通过 WindowUtil 把「想让窗口多大」交过来。
	 * 只记录，原生窗口一次都不动。
	 */
	public static function noteWindowSize(w:Int, h:Int):Void
	{
		externalWindowScript = true;
		if (w > 0) wantW = w;
		if (h > 0) wantH = h;
	}

	/** 同上，位置只记录（手机上窗口一律居中）。 */
	public static function noteWindowMove(x:Int, y:Int):Void
	{
		externalWindowScript = true;
		wantX = x;
		wantY = y;
	}

	/**
	 * 把模组对原生窗口的写入变成「只记录给假窗口用」。
	 * 脚本每帧写 window.width/height/x/y，安卓后端原本会真的缩 surface 并挪位，
	 * 屏幕边沿露出窗口外面 —— 那条灰边就是这么来的。
	 */
	public static function installGeometryHook():Void
	{
		#if (android || ios)
		if (hookInstalled || FlxG.stage == null || FlxG.stage.window == null) return;
		@:privateAccess
		{
			Window.geometryHook = {
				resize: function(w:Int, h:Int, byWidth:Bool, byHeight:Bool)
				{
					// 只认真正被改的那一边：set_width 内部也会走 resize(value, __height)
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
			};
		}
		hookInstalled = true;
		#end
	}

	public static function init():Void
	{
		if (inited) return;
		inited = true;
		if (Lib.current == null || Lib.current.stage == null) return;

		if (Std.isOfType(FlxG.scaleMode, FunkinRatioScaleMode)) savedScaleMode = FlxG.scaleMode;

		installGeometryHook();

		// 关键：apply 必须跑在**相机 update 之后**。
		// 以前挂在 ENTER_FRAME 上，比 FlxCamera.update 早，而 camGame 是
		// `FlxG.camera.follow(camFollow, LOCKON)` 的（PlayState 第 772 行），follow 每帧
		// 重算视口位置 —— 我们刚写进去的 cam.x / cam.y 当场被覆盖回居中。
		// 表现就是：缩放生效（follow 不写 zoom），但窗口永远居中、位移怎么改都不动。
		// postUpdate 在 state.update（含相机 follow）之后、绘制之前，写进去就生效。
		FlxG.signals.postUpdate.add(apply);

		// 渲染前再压一次真实窗口尺寸，避免「脚本刚写完就被拿去渲染」那一帧漏出去
		FlxG.signals.postUpdate.add(forceFullWindow);

		// 出歌/换状态一律还原，避免窗口样子被带回其它界面
		FlxG.signals.preStateSwitch.add(reset);
	}

	/** 注册一个「不要跟着缩小」的相机（hitbox / 十字键 / 暂停键）。 */
	/** 免缩放，但位置跟着窗口走（HUD 要跟着窗口动，只是不缩）。 */
	public static function registerFollowCamera(cam:FlxCamera):Void
	{
		if (cam != null && follow.indexOf(cam) == -1) follow.push(cam);
	}

	public static function registerAlphaExemptCamera(cam:FlxCamera):Void
	{
		if (cam != null && alphaExempt.indexOf(cam) == -1) alphaExempt.push(cam);
	}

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

	/** 把真实窗口压回满屏（安卓上这就是「别让画布变小」）。 */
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
		externalWindowScript = false;

		forceRatioScaleMode();
		forceFullWindow();

		if (FlxG.game != null) FlxG.game.alpha = 1;

		restoreAllCameras();
	}

	/** 把「想要的窗口几何」投射到内容相机上。 */
	public static function apply():Void
	{
		// 没有模组脚本碰窗口的曲子（绝大多数）每帧只做这一次判断就退出：
		// 底下那些 forceFullWindow / 读 display.bounds 都是原生调用，没必要每首歌每帧都跑。
		if (!externalWindowScript)
		{
			diag = 'A 无脚本上报';
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			return;
		}

		// 子状态（暂停 / 选人 / 设置）打开时，假窗口一律还原。
		// 这些界面的相机是 `CameraUtil.lastCamera`（FlxG.cameras.list 的最后一台），
		// 而它们的菜单、方向键、A/B 全都挂在这一台上 —— 只要这台相机参与了缩放或位移，
		// 整个界面就跟着缩进去、按键也就对不上位置。子状态本来也不该跟游戏内容一起缩。
		if (FlxG.state != null && FlxG.state.subState != null)
		{
			// 只认暂停 / 死亡这两个界面。
			// 不能写「只要有 substate 就还原」—— PlayState 在正常游玩时也挂着 substate，
			// 那样每帧都会还原相机并直接 return，整首歌彻底不窗口化（实测就是满高 16:9 + 两侧黑边）。
			diag = 'B 子状态';
			final cn:String = Type.getClassName(Type.getClass(FlxG.state.subState));
			if (cn != null && (cn.indexOf('PauseSubState') != -1 || cn.indexOf('GameOverSubState') != -1))
			{
				if (currentScale != 1)
				{
					restoreAllCameras();
					currentScale = 1;
				}
				return;
			}
		}

		installGeometryHook();

		if (FlxG.game == null) return;

		final stage = (Lib.current != null) ? Lib.current.stage : null;
		if (stage == null) return;

		final win = FlxG.stage.window;
		if (win == null) return;

		final bounds = win.display.bounds;
		final dispW = bounds.width > 0 ? bounds.width : stage.stageWidth;
		final dispH = bounds.height > 0 ? bounds.height : stage.stageHeight;
		if (dispW <= 0 || dispH <= 0) return;

		// ① 尺寸/位置只认脚本上报的值（见 noteWindowSize / geometryHook），
		//    原生窗口从头到尾没被改过，读它只会读到满屏。
		forceFullWindow();
		forceRatioScaleMode();

		// ② 缩放：以满屏为 1，手机上下限 0.45（再小就按不到了）
		if (wantW <= 0) wantW = dispW;
		if (wantH <= 0) wantH = dispH;
		var s = Math.min(wantW / dispW, wantH / dispH);
		// 再压一档：脚本算出来的窗口在 20:9 屏上还是偏大，按 0.86 收一点
		s *= 0.86;
		if (!Math.isFinite(s)) s = 1;
		if (s > 1) s = 1;
		if (s > 0.995) s = 1;
		if (s < 0.45) s = 0.45;

		// ③ 位置：**只做居中**。
		//    之前把脚本上报的窗口左上角 (wantX/wantY) 当绝对坐标换算过来，
		//    只要脚本那边的「居中位置」和引擎这边的居中点差一点，整幅画面就会斜到一边去
		//    （实测就是偏右下、背景不居中）。这里直接把内容钉在屏幕正中，
		//    脚本的位移量先不参与，等居中/大小/按键这几件事定死再单独接回位移。
		final boxW = FlxG.width * s;
		final boxH = FlxG.height * s;

		// ④ 位置：模组上报的是「窗口左上角 + 窗口尺寸」，坐标空间就是屏幕像素
		//    （长边 x 短边，和它自己用的 MaxWinX/MaxWinY 一致）。
		//    这里把**整个窗口矩形**投到画布上，再以它的**中心**对齐 ——
		//    因为我们在手机上还要额外缩小一档（s 里那个 0.86），缩完左上角就不是居中位置了。
		//    之前是拿「左上角落点」做减法，两个落点不同源、缩放后也不重合，于是：
		//      静止时 → 偏右下；有位移时 → 差值和居中量互相抵消，看着就是「不动」。
		final maxX:Float = funkin.utils.WindowUtil.get_monitorResolutionWidth();
		final maxY:Float = funkin.utils.WindowUtil.get_monitorResolutionHeight();
		var ox:Float = (FlxG.width - boxW) * 0.5;
		var oy:Float = (FlxG.height - boxH) * 0.5;
		if (maxX > 0 && maxY > 0)
		{
			final kX:Float = FlxG.width / maxX;
			final kY:Float = FlxG.height / maxY;
			// 模组窗口的中心点（它静止时报的落点，中心就是屏幕中心）
			final pcx:Float = (wantX + wantW * 0.5) * kX;
			final pcy:Float = (wantY + wantH * 0.5) * kY;
			ox = pcx - boxW * 0.5;
			oy = pcy - boxH * 0.5;
		}

		// 满屏且没有位移 = 就是普通状态，相机还原成原样
		// （注意：不能在 s==1 时直接 return —— 模组有几段是把窗口**保持满屏**再甩出屏幕/滑回来，
		//   那样位置动画会被这段短路整个吞掉，实机上就是「原版从屏幕外滑进来的段落没有了」。）
		if (s == 1 && Math.abs(ox) < 0.5 && Math.abs(oy) < 0.5 && alpha >= 0.999)
		{
			diag = 'C 满屏';
			if (currentScale != 1)
			{
				restoreAllCameras();
				currentScale = 1;
			}
			return;
		}

		ensureBackdrop();
		applyToCameras(s, ox, oy, alpha);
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
			// 一定要判等：FlxCamera 的 width/height setter 会重建整块 render target，
			// 每帧无条件赋值等于每帧重建一次 2400x1080 的画布。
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
	 * 只改 `zoom`、相机的 `x/y` 和相机底色，**绝不动视口尺寸**。
	 * 改 `cam.width/height` 会让 Flixel 每帧重建该相机的 render target，
	 * 模组的窗口尺寸是 tween 连续变的，等于每帧重建四个画布 —— 手机上就是全曲掉帧。
	 * 露出来的部分不靠视口裁，而是把相机底色设成全透明，让底下那层全屏黑透上来。
	 */
	static function applyToCameras(s:Float, ox:Float, oy:Float, a:Float):Void
	{
		final list = FlxG.cameras.list;

		for (cam in list)
		{
			if (cam == null) continue;
			if (cam == backdrop) continue;
			// 白名单，不是黑名单：只有「内容相机」会被缩，camHUD/camOther 只跟随位移，
			// 其它一切相机（hitbox、虚拟键、暂停界面、选人、后台）**一律不碰**。
			// 之前的写法是「注册过豁免的才跳过」，漏掉一个 —— 比如暂停界面重建相机、
			// 选人临时挂的 pad 相机 —— 那个相机就整块跟着缩了，按键也跟着错位。
			final isContent = (cam == FlxG.camera);
			final isFollow = (follow.indexOf(cam) != -1);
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

			// 窗口透明度：桌面端是「整个窗口变透明」，手机上等于画面淡到黑底。
			// 之前 FakeWindow.alpha 只存不用，模组 800 拍那段 `setWindowAlpha(0.0001, 0)`
			// （窗口整块消失、像被切到后台）在手机上完全没发生。
			if (!isAlphaExempt)
			{
				final targetA = st.baseA * a;
				if (Math.abs(cam.alpha - targetA) > 0.001) cam.alpha = targetA;
			}

			if (!isContent)
			{
				// 不缩放，但跟着窗口位移（否则窗口甩出去的时候 HUD 纹丝不动，看着就像没跟着走）
				if (follow.indexOf(cam) != -1)
				{
					if (Math.abs(cam.x - ox) > 0.5) cam.x = ox;
					if (Math.abs(cam.y - oy) > 0.5) cam.y = oy;
				}
				continue;
			}

			// 模组自己会改 zoom（FNF 每拍的 camZooming 都会改）。
			// 但**只在没在缩放的时候**跟随它：窗口期如果还跟随，等于每帧把「我们乘过 s 的 zoom」
			// 当成模组的新意图、再除一次 s 当基准，缩放会被自己逐帧抵消掉，
			// 画面不缩却还在偏移 —— 表现就是内容往一边飘、另一半全黑。
			if (st.s >= 0.999 && Math.abs(cam.zoom - st.appliedZ) > 0.0001) st.baseZ = cam.zoom;

			final newZ = st.baseZ * s;
			if (Math.abs(cam.zoom - newZ) > 0.0001) cam.zoom = newZ;

			// 底色透明：缩出来的边缘由 backdrop 的纯黑填，不会露出该相机自己的背景色
			if (cam.bgColor != 0x00000000) cam.bgColor = 0x00000000;

			cam.x = ox;
			cam.y = oy;

			st.s = s;
			st.appliedZ = newZ;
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
			cam.alpha = st.baseA;
			cam.x = st.baseX;
			cam.y = st.baseY;
			cam.bgColor = st.baseBg;
			cam.width = Math.round(st.baseW);
			cam.height = Math.round(st.baseH);
			cam.x = st.baseX;
			cam.y = st.baseY;
			// 相机 alpha 不恢复：Suki 自己用 camHUD.alpha 做演出，我们覆盖就是全黑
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
