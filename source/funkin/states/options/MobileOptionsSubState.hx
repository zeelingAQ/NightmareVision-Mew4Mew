package funkin.states.options;

import flixel.FlxG;

/**
 * 手机端设置：之前引擎没有这个页面，导致手机上没法调游戏内按键
 * （hitbox / 十字键 / 暂停键都只能在代码里写死）。
 */
class MobileOptionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Mobile Settings';
		rpcTitle = 'Mobile Settings Menu'; // for Discord Rich Presence

		var option:Option = new Option('In-Game Buttons', // Name
			'Which touch controls to show while playing.\nHitbox = 4 lanes (piano style), D-Pad = arrows, Both = both.', // Description
			'mobileControlMode', // Save data variable name
			STRING, // Variable type
			'Hitbox', // Default value
			['Hitbox', 'D-Pad', 'Both']); // Options
		addOption(option);

		var option:Option = new Option('Invisible Hitbox',
			"If checked, the hitbox will become invisible.", 'invisibleHitbox', BOOL, false);
		addOption(option);

		var option:Option = new Option('Fake Window',
			"Songs that shrink the desktop window (suki) get a shrunk picture on the phone instead.\nTurn this off if a song goes black or the picture disappears - it goes back to plain fullscreen.",
			'mobileFakeWindow', BOOL, false);
		addOption(option);

		var option:Option = new Option('Shader Level',
			"How many full-screen shader passes may be active at once (counted across all cameras, not per camera).\nEvery extra shader is one full-screen pass - phone GPUs drop to a slideshow with 3-4 of them.\n0 = off, 1 = one, 2 = two (default), 3 = no limit (desktop look).",
			'mobileShaderLimit', INT, 2);
		addOption(option);

		var option:Option = new Option('Show FPS',
			"Draw the live frame rate in the top-left corner. Only useful when hunting a stutter - keep it off otherwise.",
			'mobileShowFps', BOOL, false);
		addOption(option);

		super();
	}
}
