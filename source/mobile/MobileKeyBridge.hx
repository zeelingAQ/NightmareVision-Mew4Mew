package mobile;

#if mobile
import flixel.FlxG;
import flixel.input.keyboard.FlxKey;

import funkin.backend.MusicBeatState;
import funkin.backend.MusicBeatSubstate;
import mobile.backend.flixel.input.TouchInputID;
import mobile.backend.MobileUtil;

/**
 * Bridges the on-screen virtual pad to `FlxG.keys`, so that mod scripts written
 * for desktop input (`FlxG.keys.justPressed.LEFT`, `justPressed.ENTER`, ...)
 * also respond to touch on mobile.
 *
 * Mod content is never modified: pad presses are mirrored into the engine's own
 * key states, which is exactly where desktop scripts read from.
 *
 * Two rules keep a single tap from firing twice (which used to move a menu twice
 * or jump right back out of the screen you just entered):
 *  - a pad button only mirrors a press once it has been seen released (`armed`),
 *  - switching state releases everything and mutes the bridge for a few frames.
 */
class MobileKeyBridge
{
	static var inited:Bool = false;

	/** Key codes currently held by this bridge (so we never release a real key press). */
	static var held:Map<Int, Bool> = new Map<Int, Bool>();

	/** Pad buttons that still need to be seen released before they can fire again. */
	static var armed:Map<Int, Bool> = new Map<Int, Bool>();

	/** Frames left of the mute window used right after a state switch. */
	static var muteFrames:Int = 0;

	/** Pad instance seen last frame, so a swapped pad counts as "released". */
	static var lastPad:Dynamic = null;

	/** Which keys each pad button mirrors: both arrow-key and WASD/Z-X style scripts are covered. */
	// 一个按钮只镜像一个按键。以前为了让 WASD / Z-X 的脚本也能用，一个按钮镜像了
	// 两三个键，结果脚本里「if A ... ; if B ...」两段都成立，点一下菜单就走两格。
	static final MAP:Array<{pad:TouchInputID, keys:Array<FlxKey>}> = [
		{pad: TouchInputID.LEFT,  keys: [FlxKey.LEFT]},
		{pad: TouchInputID.RIGHT, keys: [FlxKey.RIGHT]},
		{pad: TouchInputID.UP,    keys: [FlxKey.UP]},
		{pad: TouchInputID.DOWN,  keys: [FlxKey.DOWN]},
		{pad: TouchInputID.A,     keys: [FlxKey.ENTER]},
		{pad: TouchInputID.B,     keys: [FlxKey.ESCAPE]}
	];

	public static function init():Void
	{
		if (inited) return;
		inited = true;

		// preUpdate runs right after FlxG.inputs.update(), the same window the real
		// keyboard uses, so justPressed / justReleased keep their one-frame length.
		FlxG.signals.preUpdate.add(sync);
		FlxG.signals.preStateSwitch.add(onStateSwitch);
	}

	static function onStateSwitch():Void
	{
		releaseAll();
		disarmAll();
		lastPad = null;
		muteFrames = 3;
	}

	/** No button may fire until it has been seen released again. */
	static function disarmAll():Void
	{
		for (entry in MAP)
			armed.set(cast entry.keys[0], false);
	}

	static function releaseAll():Void
	{
		for (code in [for (k in held.keys()) k])
		{
			if (held.get(code))
			{
				held.set(code, false);
				setKey(code, false);
			}
		}
	}

	static function getActivePad():Dynamic
	{
		var state = FlxG.state;
		if (state != null)
		{
			var sub = state.subState;
			if (sub != null && Std.isOfType(sub, MusicBeatSubstate))
			{
				var mbs:MusicBeatSubstate = cast sub;
				if (mbs.virtualPad != null) return mbs.virtualPad;
			}
		}

		return (MusicBeatState.instance != null) ? MusicBeatState.instance.virtualPad : null;
	}

	static function sync():Void
	{
		// MobileUtil.updateInputMethod 看到 `FlxG.keys.justPressed.ANY` 就把输入方式判成
		// 键盘，随后 `setControlsState` 会把整套虚拟键隐藏起来——而我们正好在往
		// FlxG.keys 里镜像按键，于是「点一下就整片消失」。这里每帧压回触屏。
		@:privateAccess
		MobileUtil.isTouchActive = true;

		if (muteFrames > 0)
		{
			muteFrames--;
			releaseAll();
			lastPad = getActivePad();
			return;
		}

		final pad:Dynamic = getActivePad();

		// A different pad (state / substate swap) never inherits a held finger.
		if (pad != lastPad)
		{
			lastPad = pad;
			releaseAll();
			disarmAll();
		}

		for (entry in MAP)
		{
			final code0:Int = cast entry.keys[0];
			var down:Bool = (pad != null) ? pad.isPressed(entry.pad) : false;

			if (!down)
			{
				armed.set(code0, true);
				if (held.exists(code0) && held.get(code0))
				{
					for (key in entry.keys)
					{
						final code:Int = cast key;
						held.set(code, false);
						setKey(code, false);
					}
				}
				continue;
			}

			// 必须等这一下真的松开过（armed）才允许再触发，否则按住不放会在
			// 切换界面后继续当作新的一次按下，表现就是一按跳两格 / 按一下又退回来
			final canFire:Bool = (armed.exists(code0) && armed.get(code0));
			if (!canFire || (held.exists(code0) && held.get(code0))) continue;

			armed.set(code0, false);
			for (key in entry.keys)
			{
				final code:Int = cast key;
				held.set(code, true);
				setKey(code, true);
			}
		}
	}

	static function setKey(code:Int, down:Bool):Void
	{
		var input:Dynamic = @:privateAccess FlxG.keys._keyListMap.get(code);
		if (input == null) return;

		if (down) input.press() else input.release();
	}
}
#end
