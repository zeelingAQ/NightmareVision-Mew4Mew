package funkin.mobile;

#if (android || ios)
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.states.PlayState;

/**
 * 临时排查用：在 Cutie-MewMew-Magic 上把对手/倒影的坐标与脚本共享变量直接画在屏幕上，
 * 方便一眼看出「倒影在 1640 左右上移」到底是公式没跑、变量没共享、还是动画高度不一致。
 * 只对 Cutie 这一首生效，其它歌曲无任何影响。
 */
class ShadowDebug
{
	public static var enabled:Bool = false;

	static var txt:FlxText = null;

	public static function init():Void
	{
		txt = null;
		enabled = false;

		final ps = PlayState.instance;
		if (ps == null || PlayState.SONG == null) return;

		final song:Null<String> = PlayState.SONG.song;
		if (song == null || song.toLowerCase().indexOf('cutie') == -1) return;

		txt = new FlxText(8, 8, 0, '', 16);
		txt.setFormat(null, 16, FlxColor.YELLOW);
		txt.cameras = [ps.camHUD];
		txt.scrollFactor.set();
		txt.zIndex = 9999;
		ps.add(txt);
		enabled = true;
	}

	public static function update():Void
	{
		if (!enabled || txt == null) return;

		final ps = PlayState.instance;
		if (ps == null || ps.scripts == null) return;

		final sh = ps.scripts.scriptShareables;
		if (sh == null)
		{
			txt.text = 'no shareables';
			return;
		}

		final dad:Dynamic = sh.get('dad');
		final shd:Dynamic = sh.get('dadShadow');
		final stupid:Dynamic = sh.get('stupid');

		var s = 'step ${ps.curStep}  stupid=${_v(stupid)}  hasStupid=${sh.exists('stupid')}';
		s += '\ndad.y=${_f(dad, 'y')}  off=${_p(dad, 'animOffset')}  fh=${_f(dad, 'frameHeight')}';
		s += '\nshd.y=${_f(shd, 'y')}  off=${_p(shd, 'animOffset')}  fh=${_f(shd, 'frameHeight')}';
		s += '\nanim=${_anim(shd)}  dadAnim=${_anim(dad)}';

		txt.text = s;
	}

	static function _v(v:Dynamic):String
	{
		if (v == null) return 'null';
		return Std.string(v);
	}

	static function _f(obj:Dynamic, field:String):String
	{
		if (obj == null) return '-';
		final v:Dynamic = Reflect.getProperty(obj, field);
		if (v == null) return '-';
		final f:Float = cast v;
		return Std.string(Math.round(f * 10) / 10);
	}

	static function _p(obj:Dynamic, field:String):String
	{
		if (obj == null) return '-';
		final v:Dynamic = Reflect.getProperty(obj, field);
		if (v == null) return '-';
		return '${_f(v, 'x')},${_f(v, 'y')}';
	}

	static function _anim(obj:Dynamic):String
	{
		if (obj == null) return '-';
		final anim:Dynamic = Reflect.getProperty(obj, 'animation');
		if (anim == null) return '-';
		final cur:Dynamic = Reflect.getProperty(anim, 'curAnim');
		if (cur == null) return '-';
		final n:Dynamic = Reflect.getProperty(cur, 'name');
		return n == null ? '-' : Std.string(n);
	}
}
#end
