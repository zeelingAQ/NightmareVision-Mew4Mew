package funkin.utils;

#if (android || ios)
import flixel.FlxG;
import openfl.Lib;
import openfl.events.Event;

/**
 * 手机版「假窗口」。
 *
 * 桌面端模组会用 `songs/suki/window.hx` 真去改操作系统窗口的位置/大小/透明度，
 * 手机上没有可移动窗口，于是这里把**整个游戏画面**当成一个窗口来变换：
 * 缩放 + 平移 + 透明度，四周露出黑色底（模拟桌面），观感与桌面一致。
 *
 * 数据来源：脚本直接写 `FlxG.stage.window.width/height/x/y`，这些值在 lime 侧
 * 是纯 Haxe 字段（安卓后端不会真的改窗口），所以能原样读到；透明度因为 lime 走
 * 后端 getter 读不回来，改由 `WindowUtil.set_opacity` 记到 `FakeWindow.alpha`。
 */
class FakeWindow
{
	/** 假窗口透明度，由 WindowUtil.set_opacity 写入。 */
	public static var alpha:Float = 1;

	/** 是否已挂上每帧刷新。 */
	public static var inited(default, null):Bool = false;

	public static function init():Void
	{
		if (inited) return;
		inited = true;
		if (Lib.current == null || Lib.current.stage == null) return;
		Lib.current.stage.addEventListener(Event.ENTER_FRAME, _ -> apply());
	}

	/** 还原成铺满屏幕（等价于桌面端重新居中回到初始大小）。 */
	public static function reset():Void
	{
		alpha = 1;
		final win = FlxG.stage.window;
		final bounds = win.display.bounds;
		@:privateAccess
		{
			win.__width = Std.int(bounds.width);
			win.__height = Std.int(bounds.height);
			win.__x = 0;
			win.__y = 0;
		}
		apply();
	}

	/** 把「想要的窗口几何」投射到游戏画面上。 */
	public static function apply():Void
	{
		final game = FlxG.game;
		if (game == null) return;

		final win = FlxG.stage.window;
		final stage = Lib.current.stage;
		if (stage == null) return;

		final bounds = win.display.bounds;
		final dispW = bounds.width > 0 ? bounds.width : stage.stageWidth;
		final dispH = bounds.height > 0 ? bounds.height : stage.stageHeight;
		if (dispW <= 0 || dispH <= 0) return;

		// 脚本可能还没写过尺寸，这时按满屏算
		final w = win.width > 0 ? win.width : dispW;
		final h = win.height > 0 ? win.height : dispH;

		game.scaleX = w / dispW;
		game.scaleY = h / dispH;
		game.x = (win.x / dispW) * stage.stageWidth;
		game.y = (win.y / dispH) * stage.stageHeight;
		game.alpha = alpha < 0 ? 0 : (alpha > 1 ? 1 : alpha);
	}
}
#end
