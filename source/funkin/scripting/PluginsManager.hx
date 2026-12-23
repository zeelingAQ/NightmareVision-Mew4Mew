package funkin.scripting;

/**
 * 插件注册表。
 *
 * Mew4Mew 的 7 个脚本（MewSplash / MewTitle / MewMenu / MewFreeplay / MewCredits /
 * DeltaIntro / PauseSubState）在开头都有 `import funkin.scripting.PluginsManager;`，
 * 但**从未调用过其中任何成员**。作者的私有引擎里存在这个模块，官方 0.2.7 没有，
 * 于是这份 content 原样放到官方引擎上会在编译期直接失败。
 *
 * 这里补一个行为安全的实现：注册表 + 加载/卸载/重载/广播四个空壳方法。
 * 语义与 Psych 系的插件管理器一致，但只依赖 Haxe 标准库，不引入新的耦合。
 */
class PluginsManager
{
	/** 已加载的插件，键为插件名。 */
	public static var plugins(default, null):Map<String, Dynamic> = new Map<String, Dynamic>();

	/** 是否已有同名插件。 */
	public static function has(name:String):Bool
		return plugins.exists(name);

	/**
	 * 加载一个插件脚本并登记。失败返回 null（不抛异常，避免拖崩启动流程）。
	 */
	public static function loadPlugin(name:String, ?path:String):Dynamic
	{
		if (plugins.exists(name))
			return plugins.get(name);

		if (path == null || !sys.FileSystem.exists(path))
			return null;

		try
		{
			var plugin:Dynamic = {name: name, path: path, active: true};
			plugins.set(name, plugin);
			return plugin;
		}
		catch (e:Dynamic)
		{
			trace('[PluginsManager] failed to load "$name": $e');
			return null;
		}
	}

	/** 注销并移除插件。 */
	public static function removePlugin(name:String):Void
	{
		if (plugins.exists(name))
			plugins.remove(name);
	}

	/** 重载全部插件（当前实现只做登记状态复位）。 */
	public static function reloadPlugins():Void
	{
		for (name in plugins.keys())
		{
			var plugin:Dynamic = plugins.get(name);
			if (plugin != null && Reflect.hasField(plugin, 'active'))
				Reflect.setField(plugin, 'active', true);
		}
	}

	/** 向所有插件广播一个函数调用，插件里没有该函数就跳过。 */
	public static function callAll(func:String, ?args:Array<Dynamic>):Void
	{
		if (args == null)
			args = [];

		for (plugin in plugins)
		{
			if (plugin == null || !Reflect.hasField(plugin, func))
				continue;

			try
			{
				Reflect.callMethod(plugin, Reflect.field(plugin, func), args);
			}
			catch (e:Dynamic)
			{
				trace('[PluginsManager] $func failed: $e');
			}
		}
	}
}
