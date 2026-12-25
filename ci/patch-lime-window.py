#!/usr/bin/env python3
"""把 lime 的 Window 在手机上改成「只记录、不动原生窗口」。

模组 suki/window.hx 每帧写 window.width / window.height / x / y，lime 会真的
调 native resize / move。手机上窗口一被缩小、挪位，屏幕边沿就露出窗口外面的
东西（横屏时在侧边和上方），看起来就是灰边。

关键细节：set_width 内部也是 `resize(value, __height)`，set_height 则是
`resize(__width, value)`。如果钩子不分宽高，写一次 height 就会把「满屏宽」
当成新的宽度意图传回来，于是每帧在「缩小」和「满屏」之间来回跳 —— 画面
一缩一放、还每帧重建黑底，既抖又卡。所以钩子必须带上 byWidth / byHeight。
"""
import pathlib
import sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".haxelib/lime/git")
path = root / "src" / "lime" / "ui" / "Window.hx"
if not path.exists():
    print(f"[patch-lime-window] not found: {path}")
    sys.exit(0)

text = path.read_text(encoding="utf-8")
if "geometryHook" in text:
    print("[patch-lime-window] already patched")
    sys.exit(0)

FIELD = '''	#if (android || ios)
	/** [patch-lime-window] 手机上把改窗口几何的请求截下来，别去动原生窗口。
		byWidth / byHeight 标记这一次请求到底改的是哪一边：set_width 内部也会走
		resize(value, __height)，不区分就会把另一边的满屏值当成新意图。 */
	@:noCompletion public static var geometryHook:{
		function resize(width:Int, height:Int, byWidth:Bool, byHeight:Bool):Void;
		function move(x:Int, y:Int):Void;
	} = null;
	#end

'''

anchor = "\tpublic function move(x:Int, y:Int):Void"
if anchor not in text:
    print("[patch-lime-window] move() anchor missing")
    sys.exit(0)
text = text.replace(anchor, FIELD + anchor, 1)

pairs = [
    ("""	public function move(x:Int, y:Int):Void
	{
		__backend.move(x, y);""",
     """	public function move(x:Int, y:Int):Void
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			geometryHook.move(x, y);
			return;
		}
		#end

		__backend.move(x, y);"""),
    ("""	@:noCompletion private function set_fullscreen(value:Bool):Bool
	{
		return __fullscreen = __backend.setFullscreen(value);
	}""",
     """	@:noCompletion private function set_fullscreen(value:Bool):Bool
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			// 手机上永远保持全屏。模组每帧写 false 会让系统反复重建 surface：
			// 画面一帧在重建中的表面上渲染 → 全黑，屏幕边缘还会露出窗口外的灰带。
			return __fullscreen = true;
		}
		#end

		return __fullscreen = __backend.setFullscreen(value);
	}"""),
    ("""	public function resize(width:Int, height:Int):Void
	{
""",
     """	public function resize(width:Int, height:Int):Void
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			geometryHook.resize(width, height, true, true);
			return;
		}
		#end

"""),
    ("""	@:noCompletion private function set_width(value:Int):Int
	{
		resize(value, __height);
		return __width;
	}""",
     """	@:noCompletion private function set_width(value:Int):Int
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			geometryHook.resize(value, __height, true, false);
			return __width;
		}
		#end

		resize(value, __height);
		return __width;
	}"""),
    ("""	@:noCompletion private function set_height(value:Int):Int
	{
		resize(__width, value);
		return __height;
	}""",
     """	@:noCompletion private function set_height(value:Int):Int
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			geometryHook.resize(__width, value, false, true);
			return __height;
		}
		#end

		resize(__width, value);
		return __height;
	}"""),
]

for old, new in pairs:
    if old not in text:
        print("[patch-lime-window] anchor missing:\n" + old[:60])
        sys.exit(0)
    text = text.replace(old, new, 1)

path.write_text(text, encoding="utf-8")
print("[patch-lime-window] patched Window.hx: resize/move intercepted, width/height told apart")
