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
	public static var defaultMaxPerCamera:Int = 1;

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

	public static function canAdd(cameraFilters:Null<Array<openfl.filters.BitmapFilter>>):Bool
	{
		final maxPerCamera:Int = limit();
		if (maxPerCamera >= 3) return true;
		if (maxPerCamera <= 0) return false;
		if (cameraFilters == null) return true;

		var count:Int = 0;
		for (f in cameraFilters)
			if (Std.isOfType(f, openfl.filters.ShaderFilter)) count++;

		return count < maxPerCamera;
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
