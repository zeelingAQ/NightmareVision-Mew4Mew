package funkin.data;

import flixel.input.gamepad.FlxGamepadInputID;

import funkin.backend.DebugDisplay;

import flixel.input.keyboard.FlxKey;
import flixel.util.FlxSave;

import funkin.input.Controls.KeyboardScheme;
import funkin.input.Controls;

enum abstract UnderlayType(String) to String from String
{
	public var FIELD = 'Lane Underlay';
	public var SCREEN = 'Screen Dim';
	
	// @:to
	public static function toArray():Array<String> // dont want to jump to options states to update
	{
		// granted its a bit overkill to even do this for 2 options but i dunno remove it if u dont want it //or maybe i will another time
		return [FIELD, SCREEN];
	}
}

/**
 * to add new save options, make a static var with the `@saveVar` meta and itll be handled on its own
 * 
 * if you want to manually handle load and save add params to saveVar like `@saveVar(autoSave,autoLoad)`
 * 
 * for better reference on this look at keybinds
 */
@:build(funkin.backend.macro.SaveMacro.buildSaveVars('im gonna make this do smth later okay just not rn'))
class ClientPrefs
{
	// debug ------------------------------------------------------------------------//
	@saveVar public static var inDevMode:Bool = false;
	
	@saveVar public static var discordEnabled:Bool = true;
	
	@saveVar public static var fpsDisplayType:String = 'Simple';
	
	@saveVar public static var streamedMusic:Bool = false;
	
	@saveVar public static var autoPause:Bool = true;
	
	// graphics ------------------------------------------------------------------------//
	@saveVar public static var gpuCaching:Bool = true;
	
	@saveVar public static var globalAntialiasing:Bool = true;
	
	@saveVar public static var lowQuality:Bool = false;
	
	// ==== Mew4Mew 还原：以下 4 项由 mod 依赖，原版引擎缺失 ====
	#if (android || ios)
	// 手机默认关：模组 shaders.hx 是 `if (ClientPrefs.shaders)` 才挂，
	// 它挂的是 camGame.filters = [Bloom, HSLColorSwap, Wiggle] 三个全屏 ShaderFilter，
	// 外加 addShader 的 radial/blur/blue/chroma 几层 —— 2400x1080 每帧七八次全屏合成。
	// 默认开着等于「玩家以为没开 shader，其实每帧都在跑一堆」，这是全曲掉帧的大头。
	@saveVar public static var shaders:Bool = false;
	@saveVar public static var shaderIntensity:String = 'Off'; // Off / Light / Heavy
	#else
	@saveVar public static var shaders:Bool = true;
	@saveVar public static var shaderIntensity:String = 'Heavy'; // Off / Light / Heavy
	#end
	@saveVar public static var windowEffects:Bool = true;       // 窗口抖动（手机上是假窗口，见 FakeWindow）
	@saveVar public static var noteColors:Bool = true;           // 按轨道自定义音符配色
	@saveVar public static var scrollChanges:Bool = true;        // 谱面 boost 变速段
	
	@saveVar public static var unlockedFramerate:Bool = false;
	
	@saveVar public static var framerate:Int = 60;
	
	@saveVar public static var vsyncMode:VsyncMode = OFF;
	
	// visuals ------------------------------------------------------------------------//
	@saveVar public static var noteSplashType:String = 'Both';
	
	@saveVar public static var hideHud:Bool = false;
	
	@saveVar public static var showRatings:Bool = true;
	
	@saveVar public static var timeBarType:String = 'Time Left';
	
	@saveVar public static var flashing:Bool = true;
	
	@saveVar public static var camZooms:Bool = true;
	
	@saveVar public static var scoreZoom:Bool = true;
	
	@saveVar public static var healthBarAlpha:Float = 1;
	
	@saveVar public static var camFollowsCharacters:Bool = true;
	
	@saveVar public static var underlayType:String = 'Lane Underlay';
	
	@saveVar public static var underlayOpacity:Float = 0.0;
	
	// gameplay ------------------------------------------------------------------------//
	@saveVar public static var mechanics:Bool = true;
	
	@saveVar public static var modcharts:Bool = true;
	
	@saveVar public static var downScroll:Bool = false;
	
	@saveVar public static var middleScroll:Bool = false;
	
	#if mobile
	@saveVar public static var invisibleHitbox:Bool = false;
	@saveVar public static var mobileControlMode:String = 'Hitbox'; // Hitbox / D-Pad / Both
	// 默认关：原版那个右上角暂停键点开的是原版暂停界面，歌曲还照样播，
	// 起不到暂停作用，而且和模组自己的暂停界面打架。暂停交给模组。
	@saveVar public static var mobilePauseButton:Bool = false;
	// 手机端每个相机最多同时生效几个全屏 shader：0=全关 1=1 个(默认) 2=2 个 3=不限制
	@saveVar public static var mobileShaderLimit:Int = 0;
	// 屏上显示实时帧率（只在排查卡顿时开，默认关）
	@saveVar public static var mobileShowFps:Bool = false;
	#end
	
	@saveVar public static var opponentStrums:Bool = true;
	
	@saveVar public static var ghostTapping:Bool = true;
	
	@saveVar public static var noReset:Bool = false;
	
	@saveVar public static var hitsoundVolume:Float = 0;
	
	@saveVar public static var ratingOffset:Int = 0;
	
	@saveVar public static var useEpicRankings:Bool = true;
	
	@saveVar public static var toggleSplashScreen:Bool = true;
	
	@saveVar public static var epicWindow:Float = 22.5;
	
	@saveVar public static var sickWindow:Float = 45.0;
	
	@saveVar public static var goodWindow:Float = 90.0;
	
	@saveVar public static var badWindow:Float = 135.0;
	
	@saveVar public static var safeFrames:Float = 10.0;
	
	@saveVar public static var noteOffset:Int = 0;
	
	@saveVar public static var quants:Bool = false;
	
	// @saveVar public static var noteSkin:String = 'Vanilla';
	@saveVar public static var comboOffset:Array<Int> = [0, 0, 0, 0];
	
	@saveVar public static var gameplaySettings:Map<String, Dynamic> = [
		'scrollspeed' => 1.0,
		'scrolltype' => 'multiplicative',
		// anyone reading this, amod is multiplicative speed mod, cmod is constant speed mod, and xmod is bpm based speed mod.
		// an amod example would be chartSpeed * multiplier
		// cmod would just be constantSpeed = chartSpeed
		// and xmod basically works by basing the speed on the bpm.
		// iirc (beatsPerSecond * (conductorToNoteDifference / 1000)) * noteSize (110 or something like that depending on it, prolly just use note.height)
		// bps is calculated by bpm / 60
		// oh yeah and you'd have to actually convert the difference to seconds which I already do, because this is based on beats and stuff. but it should work
		// just fine. but I wont implement it because I don't know how you handle sustains and other stuff like that.
		// oh yeah when you calculate the bps divide it by the songSpeed or rate because it wont scroll correctly when speeds exist.
		'songspeed' => 1.0,
		'healthgain' => 1.0,
		'healthloss' => 1.0,
		'instakill' => false,
		'practice' => false,
		'botplay' => false,
		'opponentplay' => false
	];
	
	// note colours ------------------------------------------------------------------------//
	@saveVar public static var arrowRGBdef:Array<Array<FlxColor>> = [
		[0xFFC24B99, 0xFFFFFFFF, 0xFF3C1F56],
		[0xFF00FFFF, 0xFFFFFFFF, 0xFF1542B7],
		[0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFF9393F, 0xFFFFFFFF, 0xFF651038]];
		
	@saveVar public static var arrowRGBquant:Array<Array<FlxColor>> = [
		[0xFFE51919, 0xFFFFFF, 0xFF5B0A30], // 4th
		[0xFF193BE5, 0xFFFFFF, 0xFF0A3B5B], // 8th
		[0xFFA119E5, 0xFFFFFF, 0xFF1D0A5B], // 12th
		[0xFF26D93E, 0xFFFFFF, 0xFF24560F], // 16th
		[0xFF0000B2, 0xFFFFFF, 0xFF002247], // 20th
		[0xFFA119E5, 0xFFFFFF, 0xFF1D0A5B], // 24th
		[0xFFE5C319, 0xFFFFFF, 0xFF5B2A0A], // 32nd
		[0xFFA119E5, 0xFFFFFF, 0xFF1D0A5B], // 48th
		[0xFF13ECA4, 0xFFFFFF, 0xFF085D18], // 64th
		[0xFF3A3A6C, 0xFFFFFF, 0xFF17202B], // 96th
		[0xFF3A3A6C, 0xFFFFFF, 0xFF17202B] // 192nd
	];
	
	@saveVar public static var arrowHSV:Array<Array<Int>> = [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]];
	@saveVar public static var quantHSV:Array<Array<Int>> = [
		[0, -20, 0], // 4th
		[-130, -20, 0], // 8th
		[-80, -20, 0], // 12th
		[128, -30, 0], // 16th
		[-120, -70, -35], // 20th
		[-80, -20, 0], // 24th
		[50, -20, 0], // 32nd
		[-80, -20, 0], // 48th
		[160, -15, 0], // 64th
		[-120, -70, -35], // 96th
		[-120, -70, -35] // 192nd
	];
	@saveVar public static var quantStepmania:Array<Array<Int>> = [
		[10, -20, 0], // 4th
		[-110, -40, 0], // 8th
		[140, -20, 0], // 12th
		[50, 25, 0], // 16th
		[0, -100, -50], // 20th
		[-80, -40, 0], // 24th
		[-180, 10, -10], // 32nd
		[-35, 50, 30], // 48th
		[160, -15, 0], // 64th
		[-120, -70, -35], // 96th
		[-120, -70, -35] // 192nd
	];
	
	// keybinds ------------------------------------------------------------------------//
	// Every key has two binds, add your key bind down here and then add your control on options/ControlsSubState.hx and Controls.hx
	@saveVar(false, false) public static var keyBinds:Map<Action, Array<FlxKey>> = [
		// Key Bind, Name for ControlsSubState
		'note_left' => [A, LEFT],
		'note_down' => [S, DOWN],
		'note_up' => [W, UP],
		'note_right' => [D, RIGHT],
		'note_dodge' => [SPACE, NONE],
		'ui_left' => [A, LEFT],
		'ui_down' => [S, DOWN],
		'ui_up' => [W, UP],
		'ui_right' => [D, RIGHT],
		'accept' => [SPACE, ENTER],
		'back' => [BACKSPACE, ESCAPE],
		'pause' => [ENTER, ESCAPE],
		'reset' => [R, NONE],
		'fullscreen' => [F11, NONE],
		'volume_mute' => [ZERO, NONE],
		'volume_up' => [NUMPADPLUS, PLUS],
		'volume_down' => [NUMPADMINUS, MINUS],
		'debug_1' => [SEVEN, NONE],
		'debug_2' => [EIGHT, NONE],
		'soft_reload' => [F5, NONE],
		'hard_reload' => [F6, NONE],
		'switch_debug_display' => [F3, NONE]
	];
	
	public static var defaultKeys:Map<Action, Array<FlxKey>> = null;
	
	public static var gamepadBinds:Map<Action, Array<FlxGamepadInputID>> = [
		'note_up' => [DPAD_UP, Y],
		'note_down' => [DPAD_DOWN, A],
		'note_left' => [DPAD_LEFT, X],
		'note_right' => [DPAD_RIGHT, B],
		'note_dodge' => [GUIDE],
		//
		'ui_left' => [LEFT_STICK_DIGITAL_LEFT, DPAD_LEFT],
		'ui_down' => [LEFT_STICK_DIGITAL_DOWN, DPAD_DOWN],
		'ui_up' => [LEFT_STICK_DIGITAL_UP, DPAD_UP],
		'ui_right' => [LEFT_STICK_DIGITAL_RIGHT, DPAD_RIGHT],
		//
		'accept' => [A, START],
		'back' => [B, BACK],
		'pause' => [START, NONE],
		'reset' => [LEFT_STICK_CLICK, NONE]
	];
	
	// using a separate map for custom binds to ensure the engine doesnt get confused on what binds are real and temporary
	@saveVar(false, false) public static var customKeys:Map<Action, Array<FlxKey>> = [];
	@saveVar(false, false) public static var customPad:Map<Action, Array<FlxGamepadInputID>> = [];
	
	public static var defaultGamepadBinds:Map<Action, Array<FlxGamepadInputID>> = null;
	
	public static function addCustomKey(name:String, keys:Array<FlxKey>)
	{
		if (name.length >= 1 && keys != null)
		{
			var tempKeys = keys;
			while (tempKeys.length < 2)
				tempKeys.push(NONE);
				
			customKeys.set(name, keyBinds.exists(name) ? keyBinds.get(name) : tempKeys);
			defaultKeys.set(name, tempKeys);
		}
		
		for (key in customKeys.keys())
		{
			final binds = customKeys.get(key);
			
			if (binds != null && binds.length >= 2 && !keyBinds.exists(key)) keyBinds.set(key, binds);
		}
	}
	
	public static function addCustomGamepad(name:String, pads:Array<FlxGamepadInputID>)
	{
		if (name.length >= 1 && pads != null)
		{
			var tempPads = pads;
			while (tempPads.length < 2)
				tempPads.push(NONE);
				
			customPad.set(name, gamepadBinds.exists(name) ? gamepadBinds.get(name) : tempPads);
			defaultGamepadBinds.set(name, tempPads);
		}
		
		for (key in customPad.keys())
		{
			final binds = customPad.get(key);
			
			if (binds != null && binds.length >= 2 && !gamepadBinds.exists(key)) gamepadBinds.set(key, binds);
		}
	}
	
	public static function loadDefaultKeys()
	{
		defaultKeys = keyBinds.copy();
		defaultGamepadBinds = gamepadBinds.copy();
	}
	
	// Editor Colours ------------------------------------------------------------------------//
	@saveVar public static var editorUIColor:FlxColor = FlxColor.fromRGB(102, 163, 255);
	@saveVar public static var editorGradColors:Array<FlxColor> = [FlxColor.fromRGB(83, 21, 78), FlxColor.fromRGB(21, 62, 83)];
	@saveVar public static var editorBoxColors:Array<FlxColor> = [FlxColor.fromRGB(58, 112, 159), FlxColor.fromRGB(138, 173, 202)];
	@saveVar public static var editorGradVis:Bool = true;
	
	@saveVar public static var chartPresetList:Array<String> = ["Default"];
	
	@saveVar public static var chartPresets:Map<String, Array<Dynamic>> = [
		"Default" => [
			[FlxColor.fromRGB(0, 0, 0), FlxColor.fromRGB(0, 0, 0)],
			false,
			[FlxColor.fromRGB(255, 255, 255), FlxColor.fromRGB(210, 210, 210)],
			FlxColor.fromRGB(250, 250, 250)
		]
	];
	
	/**
	 * Contains keys that mute the game volume
	 * 
	 * default is `0`
	 */
	public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
	
	/**
	 * Contains keys that turn down the game volume
	 * 
	 * default is `-`
	 */
	public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
	
	/**
	 * Contains keys that turn up the game volume
	 * 
	 * default is `+`
	 */
	public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];
	
	public static function flush()
	{
		FlxG.save.flush();
		
		var save:FlxSave = new FlxSave();
		save.bind('controls_v2');
		save.data.customControls = keyBinds;
		save.data.customGamepadControls = gamepadBinds;
		save.close();
		
		ModOptions.flush();
	}
	
	public static function tryBindingSave(name:String = 'funkin')
	{
		if (FlxG.save.bind(name, CoolUtil.getSavePath()) == false) // coudlnt bind the save so just fallback
		{
			@:privateAccess
			{
				final file = FlxSave.validate(FlxG.stage.application.meta.get('file'));
				final path = SaveUtil.getPath('', '$file/$name');
				
				if (FileSystem.exists(path))
				{
					final corruptedPath = path.withoutExtension() + ' (corrupted) ${Date.now().toString().replace(':', '_')}.sol';
					FileSystem.rename(path, corruptedPath);
					
					trace('Save was corrupted. corrupted save was placed at $corruptedPath');
				}
			}
			
			FlxG.save.bind(name, CoolUtil.getSavePath());
		}
	}
	
	/**
	 * You can add your own functionality here if needed beyond what `@saveVar` does. 
	 * 
	 * that being just loading the values from the flixel save
	 */
	public static function load()
	{
		if (FlxG.save.data.volume != null) FlxG.sound.volume = FlxG.save.data.volume;
		
		if (FlxG.save.data.mute != null) FlxG.sound.muted = FlxG.save.data.mute;
		
		#if (android || ios)
		// 手机上不要跟着屏幕刷新率跑：默认取 60。第一次启动时按屏幕刷新率（120/144/240）设，
		// 等于让 2400x1080 的全屏渲染一路拉满，GPU 顶着、温度上来再降频，
		// 表现就是「所有曲子都在掉帧」。桌面端保持原逻辑。
		if (FlxG.save.data.framerate == null) framerate = 60;
		#else
		if (FlxG.save.data.framerate == null) framerate = Std.int(FlxMath.bound(FlxG.stage.application.window.displayMode.refreshRate, 60, 400));
		#end
		
		changeFps(framerate);
		
		refreshVSyncMode();

		#if (android || ios)
		// 旧存档里存的是桌面默认值（shaders=true / Heavy），光改默认值对已经玩过的机器没用。
		// 迁移一次：关掉 shader，并打标记，之后玩家自己去设置里开就按他自己选的来。
		if (FlxG.save.data.androidShaderOff == null)
		{
			shaders = false;
			shaderIntensity = 'Off';
			FlxG.save.data.androidShaderOff = true;
			FlxG.save.flush();
		}

		// 假窗口是手机移植的核心演出，不是可选项。
		// 这个开关在 Options 里可见，只要有人在老版本里关过一次，存档就一直是 false，
		// suki 的 window.hx 里 `if (ClientPrefs.windowEffects)` 整段不执行 ——
		// 窗口不上报、引擎每帧还原、整首歌既不缩也不动，而且改多少代码都不会有反应。
		windowEffects = true;
		#end
		
		var save:FlxSave = new FlxSave();
		save.bind('controls_v2');
		if (save != null && save.data.customControls != null) CoolUtil.copyMapValues(save.data.customControls, keyBinds);
		if (save != null && save.data.customGamepadControls != null) CoolUtil.copyMapValues(save.data.customGamepadControls, gamepadBinds);
		reloadControls();
		
		save = FlxDestroyUtil.destroy(save);
	}
	
	/**
	 * Helper function to change the games framerate.
	 * 
	 * If `ClientPrefs.unlockedFramerate`, this will do nothing but uncap the framerate (if it hasnt been already).
	 */
	public static function changeFps(fps:Int = 60)
	{
		#if (android || ios)
		// 上限 120：旧存档里可能是 218/240（以前直接抄了屏幕刷新率），也可能开了「解锁帧率」，
		// 手机上一律夹回 [60,120]，否则就是全曲掉帧 + 发热。
		fps = Std.int(FlxMath.bound(fps <= 0 ? 120 : fps, 60, 120));
		#else
		fps = unlockedFramerate ? 0 : Std.int(FlxMath.bound(fps, 60, 400));
		#end
		
		if (fps > FlxG.drawFramerate)
		{
			FlxG.updateFramerate = fps;
			FlxG.drawFramerate = fps;
		}
		else
		{
			FlxG.drawFramerate = fps;
			FlxG.updateFramerate = fps;
		}
	}
	
	/**
	 * Updates the windows Vsync mode to match `vsyncMode`
	 */
	public static function refreshVSyncMode()
	{
		FlxG.stage.window.setVSyncMode(ClientPrefs.vsyncMode);
	}
	
	inline public static function getGameplaySetting(name:String, defaultValue:Dynamic):Dynamic
	{
		return (gameplaySettings.exists(name) ? gameplaySettings.get(name) : defaultValue);
	}
	
	public static function reloadControls()
	{
		Controls.instance.setKeyboardScheme(KeyboardScheme.Solo);
		final gamepads = Controls.instance.gamepadsAdded.copy();
		Controls.instance.removeGamepad();
		for (id in gamepads)
			Controls.instance.addDefaultGamepad(id);
			
		ClientPrefs.muteKeys = copyKey(keyBinds.get('volume_mute'));
		ClientPrefs.volumeDownKeys = copyKey(keyBinds.get('volume_down'));
		ClientPrefs.volumeUpKeys = copyKey(keyBinds.get('volume_up'));
		
		FlxG.sound.muteKeys = ClientPrefs.muteKeys;
		FlxG.sound.volumeDownKeys = ClientPrefs.volumeDownKeys;
		FlxG.sound.volumeUpKeys = ClientPrefs.volumeUpKeys;
	}
	
	public static function copyKey(arrayToCopy:Array<FlxKey>):Array<FlxKey>
	{
		var copiedArray:Array<FlxKey> = arrayToCopy.copy();
		var i:Int = 0;
		var len:Int = copiedArray.length;
		
		while (i < len)
		{
			if (copiedArray[i] == NONE)
			{
				copiedArray.remove(NONE);
				--i;
			}
			i++;
			len = copiedArray.length;
		}
		
		return copiedArray;
	}
}

@:access(flixel.util.FlxSave)
private class SaveUtil
{
	static function getPath(localPath:String, name:String):String
	{
		// Avoid ever putting .sol files directly in AppData
		if (localPath == "") localPath = getDefaultLocalPath();
		
		var directory = lime.system.System.applicationStorageDirectory;
		var path = haxe.io.Path.normalize('$directory/../../../$localPath') + "/";
		
		name = StringTools.replace(name, "//", "/");
		name = StringTools.replace(name, "//", "/");
		
		if (StringTools.startsWith(name, "/"))
		{
			name = name.substr(1);
		}
		
		if (StringTools.endsWith(name, "/"))
		{
			name = name.substring(0, name.length - 1);
		}
		
		if (name.indexOf("/") > -1)
		{
			var split = name.split("/");
			name = "";
			
			for (i in 0...(split.length - 1))
			{
				name += split[i] + "/";
			}
			
			name += split[split.length - 1];
		}
		
		return path + name + ".sol";
	}
	
	static function getDefaultLocalPath()
	{
		var meta = openfl.Lib.current.stage.application.meta;
		var path = meta["company"];
		if (path == null || path == "") path = "HaxeFlixel";
		else path = FlxSave.validate(path);
		
		return path;
	}
}
