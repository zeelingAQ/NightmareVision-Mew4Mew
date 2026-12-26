package funkin.utils;

import lime.app.Application;
import lime.graphics.Image;

import openfl.Lib;

/**
 * Utility class to make accessing window properties a bit easier
 */
@:nullSafety
class WindowUtil
{
	/**
	 * The width of the display in pixels.
	 */
	public static var monitorResolutionWidth(get, never):Float;
	
	/**
	 * The height of the display in pixels.
	 */
	public static var monitorResolutionHeight(get, never):Float;
	
	public static function get_monitorResolutionWidth():Float
	{
		final b = FlxG.stage.window.display.bounds;
		// 安卓上 display.bounds 常常还是竖屏的（宽 < 高），拿来当「屏幕宽」会把窗口算错。
		// 横屏游戏一律取长边当宽。
		#if (android || ios || fakewindow)
		return Math.max(b.width, b.height);
		#else
		return b.width;
		#end
	}
	
	public static function get_monitorResolutionHeight():Float
	{
		final b = FlxG.stage.window.display.bounds;
		#if (android || ios || fakewindow)
		return Math.min(b.width, b.height);
		#else
		return b.height;
		#end
	}
	
	public static var defaultAppTitle(get, never):String;
	
	@:nullSafety(Off)
	static function get_defaultAppTitle():String return Application.current.meta['name'];
	
	/**
	 * The current window width in pixels.
	 */
	public static var windowWidth(get, never):Int;
	
	public static inline function get_windowWidth():Int
	{
		#if (android || ios || fakewindow)
		// 模组的 window.hx 用 `get_windowWidth() / 1.33` 算默认窗口宽（≈ 屏宽的 3/4）。
		// 手机上必须给**手机屏幕的宽**（横屏取长边），否则算出来的是桌面尺寸，窗口比例全错。
		final b = FlxG.stage.window.display.bounds;
		final w = Math.max(b.width, b.height);
		final h = Math.min(b.width, b.height);

		// 模组拿它算窗口宽：DefaultWinW = get_windowWidth() / 1.33。
		// 桌面端「屏宽/1.33」意味着窗口占屏宽 75%、占屏高 100%（16:9 屏）。
		// 手机屏是 20:9，直接拿物理长边 2400 去除，窗口会占到 75% 宽 —— 比原版那圈黑边小得多，
		// 看起来就是「放得有点大」。按等效 16:9 屏宽（短边*16/9）算，占比才和桌面一致。
		if (h > 0) return Std.int(h * 16 / 9);
		if (w > 0) return Std.int(w);
		final ww = FlxG.stage.window.width;
		return ww > 0 ? Std.int(ww) : Std.int(FlxG.stage.stageWidth);
		#else
		return FlxG.stage.window.width;
		#end
	}
	
	/**
	 * The current window height in pixels.
	 */
	public static var windowHeight(get, never):Int;
	
	public static inline function get_windowHeight():Int
	{
		#if (android || ios || fakewindow)
		final b = FlxG.stage.window.display.bounds;
		final h = Math.min(b.width, b.height);
		if (h > 0) return Std.int(h);
		final wh = FlxG.stage.window.height;
		return wh > 0 ? Std.int(wh) : Std.int(FlxG.stage.stageHeight);
		#else
		return FlxG.stage.window.height;
		#end
	}
	
	/**
	 * The current `x` position of the window on the screen.
	 */
	public static var windowX(get, set):Int;
	
	public static inline function get_windowX():Int
	{
		#if (android || ios || fakewindow)
		// 手机上窗口永远满屏，x 恒为 0；但模组用 get_windowX() 当「窗口居中时的位置」做基准。
		//
		// 单位要对齐：window.hx 里写的是 `DefaultWinX = get_windowX() * 1.33`，
		// 也就是说它期望这里返回的是**逻辑像素**（乘回 1.33 之后才是屏幕像素空间，
		// 那个空间里屏宽是 2400、窗口宽是 2400/1.33≈1805）。
		// 之前这里直接返回屏幕像素的居中值（≈298），脚本再乘 1.33 得到 396，
		// 比真正的居中 x（298）右了 98 像素 —— 所有以它为基准的位移都整体偏右。
		final bb = FlxG.stage.window.display.bounds;
		final dw = Math.max(bb.width, bb.height);
		final dh = Math.min(bb.width, bb.height);
		// 和 get_windowWidth 必须用同一个窗口宽，否则脚本算出来的「居中位置」和引擎的居中点差一截，
		// 画面就会整体偏到一边去。
		final baseW:Float = (dh > 0) ? dh * 16 / 9 : dw;
		final winW:Float = baseW / 1.33;
		return Std.int((dw - winW) * 0.5 / 1.33);
		#else
		return FlxG.stage.window.x;
		#end
	}
	
	static inline function set_windowX(value:Int):Int
	{
		FlxG.stage.window.x = value;
		return value;
	}
	
	/**
	 * The current `y` position of the window on the screen.
	 */
	public static var windowY(get, set):Int;
	
	public static inline function get_windowY():Int
	{
		#if (android || ios || fakewindow)
		// 模组的窗口高 = get_windowHeight() = 整屏高（window.hx 里 DefaultWinH 就是这么来的），
		// 窗口在垂直方向本来就顶满屏幕，居中 y 恒为 0。
		// 之前这里按 (屏高 - 屏高/1.33)/2 给了一个「居中值」，等于让脚本把画面整体往下推，
		// 实机上就是人像和背景偏下。
		return 0;
		#else
		return FlxG.stage.window.y;
		#end
	}
	
	static inline function set_windowY(value:Int):Int
	{
		FlxG.stage.window.y = value;
		return value;
	}
	
	/**
	 * Gets or sets the window's borderless state.
	 */
	public static var borderless(get, set):Bool;
	
	static inline function get_borderless():Bool return FlxG.stage.window.borderless;
	
	static inline function set_borderless(value:Bool):Bool
	{
		FlxG.stage.window.borderless = value;
		return value;
	}
	
	/**
	 * Gets or sets the window opacity. Range is `0.0` (invisible) to `1.0` (fully opaque).
	 * 
	 * Note: Not supported on all platforms.
	 */
	public static var opacity(get, set):Float;
	
	static inline function get_opacity():Float
	{
		#if (android || ios || fakewindow)
		return FakeWindow.alpha;
		#else
		return FlxG.stage.window.opacity;
		#end
	}
	
	static inline function set_opacity(value:Float):Float
	{
		#if (android || ios || fakewindow)
		// 安卓没有窗口透明度，记到假窗口上
		FakeWindow.externalWindowScript = true;
		return FakeWindow.alpha = value;
		#else
		FlxG.stage.window.opacity = value;
		return value;
		#end
	}
	
	/**
	 * Gets or sets the window's minimized state.
	 */
	public static var minimized(get, set):Bool;
	
	static inline function get_minimized():Bool return FlxG.stage.window.minimized;
	
	static inline function set_minimized(value:Bool):Bool
	{
		FlxG.stage.window.minimized = value;
		return value;
	}
	
	/**
	 * Gets or sets the window's maximized state.
	 */
	public static var maximized(get, set):Bool;
	
	static inline function get_maximized():Bool return FlxG.stage.window.maximized;
	
	static inline function set_maximized(value:Bool):Bool
	{
		#if (android || ios || fakewindow)
		// 手机上「最大化」没有意义，真写下去会让系统重新布局窗口
		return false;
		#else
		FlxG.stage.window.maximized = value;
		return value;
		#end
	}
	
	/**
	 * Returns a `FlxPoint` representing the monitor's resolution.
	 */
	public static inline function getMonitorResolution():FlxPoint
	{
		return FlxPoint.weak(monitorResolutionWidth, monitorResolutionHeight);
	}
	
	/**
	 * Returns a `FlxPoint` representing the window's current position.
	 */
	public static inline function getWindowPosition():FlxPoint
	{
		return FlxPoint.weak(FlxG.stage.window.x, FlxG.stage.window.y);
	}
	
	/**
	 * Returns a `FlxPoint` representing the window's current size.
	 */
	public static inline function getWindowSize():FlxPoint
	{
		return FlxPoint.weak(FlxG.stage.window.width, FlxG.stage.window.height);
	}
	
	/**
	 * Sets the window title. Optionally append to, prepend to, or replace the current title.
	 * @param arg The string to apply. Defaults to the application name if `null`.
	 * @param append If `true`, appends `arg` to the current title.
	 * @param prepend If `true`, prepends `arg` to the current title. Takes priority over `append`.
	 */
	public static function setTitle(?arg:String, append:Bool = false, prepend:Bool = false)
	{
		arg ??= defaultAppTitle;
		
		if (prepend) FlxG.stage.window.title = arg + FlxG.stage.window.title;
		else if (append) FlxG.stage.window.title += arg;
		else FlxG.stage.window.title = arg;
	}
	
	/**
	 * Resets the window title to the default application name.
	 */
	public static inline function resetTitle()
	{
		FlxG.stage.window.title = defaultAppTitle;
	}
	
	/**
	 * Moves the window to an absolute position on the screen.
	 * @param x The target `x` coordinate.
	 * @param y The target `y` coordinate.
	 */
	/**
	 * 手机端 = 窗口几何由假窗口负责，脚本不要再直接写原生窗口。
	 * 给 content 脚本（suki/window.hx）用来分两条线走。
	 */
	#if (android || ios)
	public static var isMobile:Bool = true;
	#else
	public static var isMobile:Bool = false;
	#end

	/**
	 * 脚本要的窗口尺寸。手机端只记下来交给假窗口，桌面端才真的改窗口。
	 */
	public static function setWindowSize(width:Int, height:Int):Void
	{
		#if (android || ios || fakewindow)
		// 只记录，**不要在这里 apply**：
		// 模组 onUpdate 每帧会连着调 setWindowSize / setWindowPosition / set_opacity 三次，
		// 每次 apply 都用「新的尺寸 + 还没更新的位置」算一遍 —— 一帧内画面被摆到两三个不同位置，
		// 看起来就是一抖一抖的，而且每帧多跑三遍原生窗口调用和全相机遍历（卡顿源）。
		// 统一交给 FakeWindow 的 ENTER_FRAME 每帧做一次。
		FakeWindow.noteWindowSize(width, height);
		#else
		FlxG.stage.window.width = width;
		FlxG.stage.window.height = height;
		#end
	}

	public static inline function setWindowPosition(x:Int, y:Int)
	{
		#if (android || ios || fakewindow)
		// 不碰原生窗口：位置只交给假窗口用（写进去会让 Android 上窗口整体偏移，露出灰边）
		FakeWindow.noteWindowMove(x, y);
		#else
		FlxG.stage.window.x = x;
		FlxG.stage.window.y = y;
		#end
	}
	
	/**
	 * Centers the window on the monitor.
	 */
	public static inline function centerWindow()
	{
		FlxG.stage.window.x = Std.int((monitorResolutionWidth - FlxG.stage.window.width) / 2);
		FlxG.stage.window.y = Std.int((monitorResolutionHeight - FlxG.stage.window.height) / 2);
	}
	
	/**
	 * Centers the window around a given point.
	 * @param point The point to center on. Uses `(0, 0)` if `null`.
	 */
	public static inline function centerWindowOnPoint(?point:FlxPoint)
	{
		FlxG.stage.window.x = Std.int((point?.x ?? 0) - (FlxG.stage.window.width / 2));
		FlxG.stage.window.y = Std.int((point?.y ?? 0) - (FlxG.stage.window.height / 2));
	}
	
	/**
	 * Returns the center point of the window in screen coordinates.
	 */
	public static inline function getCenterWindowPoint():FlxPoint
	{
		return FlxPoint.weak(FlxG.stage.window.x + (FlxG.stage.window.width / 2), FlxG.stage.window.y + (FlxG.stage.window.height / 2));
	}
	
	/**
	 * Checks whether the window fits entirely within the monitor bounds.
	 */
	public static inline function isWindowOnScreen():Bool
	{
		return FlxG.stage.window.x >= 0
			&& FlxG.stage.window.y >= 0
			&& FlxG.stage.window.x + FlxG.stage.window.width <= monitorResolutionWidth
			&& FlxG.stage.window.y + FlxG.stage.window.height <= monitorResolutionHeight;
	}
	
	/**
	 * If the window is partially or fully off-screen, re-centers it on the monitor.
	 */
	public static inline function clampWindowToScreen()
	{
		if (!isWindowOnScreen()) centerWindow();
	}
	
	/**
	 * Flashes the window in the taskbar to grab the user's attention.
	 * 
	 * Note: Behavior varies by platform.
	 */
	public static inline function flash()
	{
		FlxG.stage.window.alert('', '');
	}
	
	public static function setGameDimensions(width:Int, height:Int, cameras:Array<FlxCamera>)
	{
		var newWidth:Int = width;
		var newHeight:Int = height;
		var scaledHeight:Int = height;
		
		for (camera in cameras)
		{
			camera.width = FlxG.width;
			if (newHeight <= FlxG.height)
			{
				camera.height = Std.int(FlxG.height * (FlxG.width / newHeight));
				scaledHeight = camera.height;
			}
		}
		if (!FlxG.fullscreen)
		{
			FlxG.resizeWindow(newWidth, newHeight);
			FlxG.stage.window.x = Std.int((monitorResolutionWidth - newWidth) / 2);
			FlxG.stage.window.y = Std.int((monitorResolutionHeight - newHeight) / 2);
		}
		
		var s = new funkin.backend.FunkinRatioScaleMode();
		s.height = scaledHeight;
		FlxG.scaleMode = s;
	}
	
	/**
	 * Gracefully exits the application.
	 */
	public static function exit()
	{
		openfl.system.System.exit(0);
	}
	
	#if FEATURE_DEBUG_TRACY
	/**
	 * Initialize the tracy profiler.
	 * Taken from base game: https://github.com/FunkinCrew/Funkin/blob/main/source/funkin/util/WindowUtil.hx
	 */
	public static function initTracy():Void
	{
		openfl.Lib.current.stage.addEventListener(openfl.events.Event.EXIT_FRAME, (e:openfl.events.Event) -> {
			cpp.vm.tracy.TracyProfiler.frameMark();
		});
		
		cpp.vm.tracy.TracyProfiler.setThreadName("main");
	}
	#end
	
	/**
	 * Resizes the windows and repositions it to be the in the position it opened in.
	 */
	public static function resetWindow()
	{
		#if (android || ios || fakewindow)
		FakeWindow.reset();
		return;
		#else
		final window = lime.app.Application.current.window;
		
		if (window == null) return;
		
		#if mac
		final dpiScale = 1.0;
		#else
		final dpi = lime.system.System.getDisplay(0)?.dpi ?? 96;
		final dpiScale = dpi / 96;
		#end
		
		@:privateAccess
		{
			window.width = Std.int(Main.startMeta.width * dpiScale);
			window.height = Std.int(Main.startMeta.height * dpiScale);
		}
		
		centerWindow();
		#end
	}
	
	/**
	 * Changes the windows `icon` from a file path
	 */
	public static function setIconFromPath(path:String)
	{
		if (!FunkinAssets.exists(path))
		{
			Logger.log('Could not find Icon $path', ERROR);
			return;
		}
		
		FlxG.stage.window.setIcon(Image.fromBytes(FunkinAssets.getBytes(path)));
	}

	#if (android || ios || fakewindow)
	static var __fakeWindowInit:Bool = initFakeWindow();
	
	static function initFakeWindow():Bool
	{
		FakeWindow.init();
		return true;
	}
	#end
}
