#!/usr/bin/env python3
"""把 lime 的 Window 在手机上改成「只记录、不动原生窗口」。

模组的 suki/window.hx 每帧写 window.width/height/x/y，lime 会真的调 native
去 resize/move 应用窗口。手机上窗口一旦被缩小、挪位，屏幕边沿露出窗口内容
之外的东西，看起来就是一条灰边（横屏时正好在侧边和上方）。

正确做法不是每帧再压回满屏（那等于每帧一次 surface resize，既抖又卡），
而是在写入口就把请求截下来交给应用自己算。这里给 Window 加一个静态钩子，
android / ios 下 resize()/move() 有钩子时直接 return，不碰 native。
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
	/** [patch-lime-window] 手机上把改窗口几何的请求截下来，别去动原生窗口。 */
	@:noCompletion public static var geometryHook:{
		function resize(width:Int, height:Int):Void;
		function move(x:Int, y:Int):Void;
	} = null;
	#end

'''

anchor = "\tpublic function move(x:Int, y:Int):Void"
if anchor not in text:
    print("[patch-lime-window] move() anchor missing")
    sys.exit(0)
text = text.replace(anchor, FIELD + anchor, 1)

old_move = """	public function move(x:Int, y:Int):Void
	{
		__backend.move(x, y);"""
new_move = """	public function move(x:Int, y:Int):Void
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			geometryHook.move(x, y);
			return;
		}
		#end

		__backend.move(x, y);"""
if old_move not in text:
    print("[patch-lime-window] move() body anchor missing")
    sys.exit(0)
text = text.replace(old_move, new_move, 1)

old_resize = """	public function resize(width:Int, height:Int):Void
	{
"""
new_resize = """	public function resize(width:Int, height:Int):Void
	{
		#if (android || ios)
		if (geometryHook != null)
		{
			geometryHook.resize(width, height);
			return;
		}
		#end

"""
if old_resize not in text:
    print("[patch-lime-window] resize() anchor missing")
    sys.exit(0)
text = text.replace(old_resize, new_resize, 1)

path.write_text(text, encoding="utf-8")
print("[patch-lime-window] patched Window.hx: resize/move are now interceptable")
