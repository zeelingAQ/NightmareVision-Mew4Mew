package mobile;

#if mobile
import flixel.FlxG;
import flixel.input.keyboard.FlxKey;

import funkin.backend.MusicBeatState;
import funkin.backend.MusicBeatSubstate;
import mobile.backend.flixel.input.TouchInputID;

/**
 * Bridges the on-screen virtual pad to `FlxG.keys`, so that mod scripts written
 * for desktop input (`FlxG.keys.justPressed.LEFT`, `justPressed.ENTER`, ...)
 * also respond to touch on mobile.
 *
 * Mod content is never modified: pad presses are mirrored into the engine's own
 * key states, which is exactly where desktop scripts read from.
 */
class MobileKeyBridge
{
	static var inited:Bool = false;

	/** Key codes currently held by this bridge (so we never release a real key press). */
	static var held:Map<Int, Bool> = new Map<Int, Bool>();

	/** Which keys each pad button mirrors: both arrow-key and WASD/Z-X style scripts are covered. */
	static final MAP:Array<{pad:TouchInputID, keys:Array<FlxKey>}> = [
		{pad: TouchInputID.LEFT,  keys: [FlxKey.LEFT, FlxKey.A]},
		{pad: TouchInputID.RIGHT, keys: [FlxKey.RIGHT, FlxKey.D]},
		{pad: TouchInputID.UP,    keys: [FlxKey.UP, FlxKey.W]},
		{pad: TouchInputID.DOWN,  keys: [FlxKey.DOWN, FlxKey.S]},
		{pad: TouchInputID.A,     keys: [FlxKey.ENTER, FlxKey.Z, FlxKey.SPACE]},
		{pad: TouchInputID.B,     keys: [FlxKey.ESCAPE, FlxKey.BACKSPACE, FlxKey.X]}
	];

	public static function init():Void
	{
		if (inited) return;
		inited = true;

		// preUpdate runs right after FlxG.inputs.update(), the same window the real
		// keyboard uses, so justPressed / justReleased keep their one-frame length.
		FlxG.signals.preUpdate.add(sync);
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
		var pad:Dynamic = getActivePad();

		for (entry in MAP)
		{
			var down:Bool = (pad != null) ? pad.isPressed(entry.pad) : false;

			for (key in entry.keys)
			{
				var code:Int = cast key;
				var was:Bool = held.exists(code) && held.get(code);

				if (down && !was)
				{
					held.set(code, true);
					setKey(code, true);
				}
				else if (!down && was)
				{
					held.set(code, false);
					setKey(code, false);
				}
			}
		}
	}

	static function setKey(code:Int, down:Bool):Void
	{
		var input:Dynamic = @:privateAccess FlxG.keys._keyListMap.get(code);
		if (input == null) return;

		if (down) input.press(); else input.release();
	}
}
#end
