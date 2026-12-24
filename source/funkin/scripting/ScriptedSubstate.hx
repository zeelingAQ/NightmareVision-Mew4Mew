package funkin.scripting;

import funkin.backend.FallbackState;

@:nullSafety
class ScriptedSubstate extends funkin.backend.MusicBeatSubstate
{
	public function new(scriptName:String)
	{
		super();
		
		initStateScript(scriptName, false);
		scriptGroup.parent = this;
		scriptGroup.call('onLoad');
	}
	
	override function create()
	{
		super.create();
		
		if (!scripted)
		{
			FlxG.switchState(() -> new FallbackState('failed to load ($scriptName)!\nDoes it exist?', () -> FlxG.switchState(MainMenuState.new)));
			return;
		}
		
		scriptGroup.call('onCreate');

		#if mobile
		// Mod scripts are written against desktop keyboard input and never add a pad
		// themselves. Only mount the keys this particular screen actually reads.
		if (virtualPad == null)
		{
			var layout = funkin.mobile.PadLayouts.forScript(scriptName);
			if (layout != null)
			{
				addVirtualPad(layout.dpad, layout.action);
				addVirtualPadCamera();
			}
		}
		#end
	}
}
