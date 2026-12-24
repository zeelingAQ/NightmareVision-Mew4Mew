package funkin.mobile;

/**
 * 每个脚本界面真正用到的按键。
 *
 * 表的内容是把 `content/Mew-Mew/scripts/{states,substates}/*.hx` 里的
 * `FlxG.keys.justPressed.*` 逐条数出来的，不再统统挂 `LEFT_FULL + A_B`：
 * 挂多余的键不光挡画面，B(ESCAPE) 这种在歌曲里是会直接开暂停菜单的。
 */
class PadLayouts
{
	/**
	 * @return null 表示这个界面一个屏幕按键都不需要
	 */
	public static function forScript(name:String):Null<{dpad:String, action:String}>
	{
		var n:String = (name == null) ? '' : name.toLowerCase();

		// MewSplash：纯定时器自动过场，不需要任何键
		if (n.indexOf('mewsplash') >= 0) return null;

		// MewTitle / DeltaIntro：只读 ENTER（标题页还能直接点 ENTER 文字）
		if (n.indexOf('title') >= 0 || n.indexOf('deltaintro') >= 0) return {dpad: 'NONE', action: 'A'};

		// FirstTime：LEFT / RIGHT + ENTER
		if (n.indexOf('firsttime') >= 0) return {dpad: 'LEFT_RIGHT', action: 'A'};

		// MewMenu：UP / DOWN + ENTER + ESCAPE(返回)
		if (n.indexOf('mewmenu') >= 0 || n.indexOf('mainmenu') >= 0) return {dpad: 'UP_DOWN', action: 'A_B'};

		// MewFreeplay：四向 + ENTER + ESCAPE
		if (n.indexOf('freeplay') >= 0) return {dpad: 'LEFT_FULL', action: 'A_B'};

		// MewCredits：LEFT / RIGHT + ENTER + ESCAPE
		if (n.indexOf('credits') >= 0) return {dpad: 'LEFT_RIGHT', action: 'A_B'};

		// 模组自己的暂停菜单：UP / DOWN + ENTER + ESCAPE
		if (n.indexOf('pause') >= 0) return {dpad: 'UP_DOWN', action: 'A_B'};

		// 选人：LEFT / RIGHT + ENTER，**不要 B**（B 是 ESCAPE，歌曲里等于暂停）
		if (n.indexOf('character') >= 0 || n.indexOf('select') >= 0) return {dpad: 'LEFT_RIGHT', action: 'A'};

		return {dpad: 'LEFT_FULL', action: 'A_B'};
	}
}
