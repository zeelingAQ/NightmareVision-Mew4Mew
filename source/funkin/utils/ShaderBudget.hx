package funkin.utils;

/**
 * 手机端的全屏 shader 预算。
 *
 * 每个相机上的 `ShaderFilter` 都是一次**整屏采样 pass**。模组作者在桌面上往同一个相机
 * 叠三四个 shader 毫无感觉（桌面 GPU + 大核），手机上就是每帧好几次全屏 pass，
 * 实测直接从 100 帧掉到 4 帧。
 *
 * 这里给每个相机能同时生效的 shader 数量设上限，多出来的直接忽略（不报错、不影响其它逻辑），
 * 这样开 shader 也能跑。想恢复到桌面那种「全都上」的观感，把 maxPerCamera 调大即可。
 */
class ShaderBudget
{
	/** 兜底值；真正生效的是 ClientPrefs.mobileShaderLimit（0=全关 1=1 个 2=2 个 3=不限）。 */
	public static var defaultMaxPerCamera:Int = 2;

	/** 当前全局还活着的 shader pass 数。 */
	static var active:Int = 0;

	/** 是否把被丢弃的 shader 记进 diag.log，方便排查「某个效果没出来」。 */
	public static var logSkipped:Bool = true;

	/** 统计被丢掉的 shader 名字，出问题时可查。 */
	public static var skipped:Array<String> = [];

	static inline function limit():Int
	{
		#if mobile
		return funkin.data.ClientPrefs.mobileShaderLimit;
		#else
		return 3;
		#end
	}

	/**
	 * 按「整屏 pass 总数」限，而不是「每个相机几个」。
	 * 一帧里每多一个 ShaderFilter 就是多一次全屏采样，跟它挂在哪个相机无关；
	 * 模组常把同一首曲子的 3 个相机各挂 1 个，按相机算等于没限住。
	 */
	public static function canAdd(cameraFilters:Null<Array<openfl.filters.BitmapFilter>>):Bool
	{
		final max:Int = limit();
		if (max >= 3) return true;
		if (max <= 0) return false;
		return active < max;
	}

	/** 真的挂上去了，记一个。 */
	public static function acquired():Void
	{
		active++;
	}

	/** 摘掉了，退一个。 */
	public static function released():Void
	{
		if (active > 0) active--;
	}

	/** 换歌时清零（相机销毁不会回调 removeShader，别让计数一直涨着）。 */
	public static function resetBudget():Void
	{
		active = 0;
	}

	public static function noteSkipped(?name:String):Void
	{
		if (!logSkipped) return;
		final n:String = (name == null) ? '?' : name;
		skipped.push(n);
		#if FLX_DEBUG
		trace('shader budget: skipped $n');
		#end
	}
}
