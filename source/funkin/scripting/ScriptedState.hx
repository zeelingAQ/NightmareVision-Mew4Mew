package funkin.scripting;

import funkin.backend.FallbackState;

@:nullSafety
class ScriptedState extends MusicBeatState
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
		// themselves, so every scripted state gets a working one by default.
		if (virtualPad == null)
		{
			addVirtualPad('LEFT_FULL', 'A_B');
			addVirtualPadCamera();
		}
		#end
	}
}
