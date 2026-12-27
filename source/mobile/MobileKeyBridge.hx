package mobile;

#if mobile
import flixel.FlxG;
import flixel.input.keyboard.FlxKey;
import flixel.FlxCamera;
import flixel.input.touch.FlxTouch;

import funkin.backend.MusicBeatState;
import funkin.backend.MusicBeatSubstate;
import mobile.backend.MobileUtil;
import mobile.backend.flixel.TouchButton;
import mobile.backend.flixel.input.TouchInputID;

/**
 * 把屏幕按键喂给 `FlxG.keys`，让桌面写法的模组脚本（`FlxG.keys.justPressed.LEFT`）也能用。
 *
 * 这一版是重写过的：**不再读 TouchButton 自己的输入状态**，只拿按钮的矩形做命中测试，
 * 自己按「一根手指 -> 一个键」来发 press / release。
 *
 * 为什么必须这样：TouchButton 自己响应触摸会把按下写进 `Controls`，我们再把同一根手指
 * 镜像成 `FlxG.keys`，等于一次点击被两套输入系统各消费一次；再叠加 `MobileUtil`
 * 因为看到 `FlxG.keys.justPressed` 就把输入方式判成键盘、把按钮 `active=false` 藏起来，
 * 手指还按着时按钮又被显示回来 -> 又是一次新的 justPressed。表现就是「按一下跳好几个」。
 *
 * 所以现在：按钮只当贴图（菜单键 active 恒为 false），输入完全由这里按触摸点算，
 * 一根手指在一次按下期间只会产生一次 press。
 */
class MobileKeyBridge
{
	static var inited:Bool = false;

	/** 这桥当前按住的键（避免误放真实键盘的按键）。 */
	static var held:Map<Int, Bool> = new Map<Int, Bool>();

	/** 手指 id -> 它按住的键。 */
	static var touchKeys:Map<Int, FlxKey> = new Map<Int, FlxKey>();

	/** 键 -> 按住它的手指 id（同一个键只认第一根手指）。 */
	static var keyTouches:Map<Int, Int> = new Map<Int, Int>();

	/** 手指 id -> 被按下的按钮（只用于视觉反馈）。 */
	static var touchButtons:Map<Int, TouchButton> = new Map<Int, TouchButton>();

	/** 切状态后的静音帧数，避免「进场的那一下」被当成新输入。 */
	static var muteFrames:Int = 0;

	/** 每个键上一次 press 的时间，挡住「一次点击被拆成多个 touch」的抖动。 */
	static var lastPressTime:Map<Int, Float> = new Map<Int, Float>();

	static inline var REpress_GUARD:Float = 0.12;

	/** 复用，避免每次命中测试都新建一个矩形。 */
	static var screenRect:flixel.math.FlxRect;

	public static function init():Void
	{
		if (inited) return;
		inited = true;

		// preUpdate 紧跟在 FlxG.inputs.update() 之后，和真实键盘同一时间窗，
		// justPressed / justReleased 都还只占一帧。
		FlxG.signals.preUpdate.add(sync);
		FlxG.signals.preStateSwitch.add(onStateSwitch);
	}

	static function onStateSwitch():Void
	{
		releaseAll();
		clearTouches();
		muteFrames = 3;
	}

	static function clearTouches():Void
	{
		for (t in touchButtons.keys())
		{
			final btn = touchButtons.get(t);
			if (btn != null && btn.exists) btn.status = TouchButton.NORMAL;
		}
		touchKeys.clear();
		keyTouches.clear();
		touchButtons.clear();
	}

	public static function releaseAllHeld():Void
	{
		releaseAll();
		clearTouches();
	}

	static function releaseAll():Void
	{
		for (code in [for (k in held.keys()) k])
		{
			if (held.get(code))
			{
				held.set(code, false);
				releaseKey(code);
			}
		}
	}

	/**
	 * 同时认一批 pad，而不是「一个」。
	 * 选人（charSelectPad）和暂停（子状态自己的 pad）都是临时换 pad：
	 * 只要哪一处没换过来、或者换的顺序和 hitTest 取的那台相机对不上，
	 * 整套按键就画得出来但按不动。这里把所有「可见且 active」的 pad 都收进来，
	 * 点到哪个算哪个，不再依赖某一次赋值的时序。
	 */
	static function getActivePads():Array<Dynamic>
	{
		var out:Array<Dynamic> = [];

		if (MusicBeatState.instance != null && MusicBeatState.instance.virtualPad != null)
			out.push(MusicBeatState.instance.virtualPad);

		var state = FlxG.state;
		if (state != null)
		{
			var sub = state.subState;
			if (sub != null && Std.isOfType(sub, MusicBeatSubstate))
			{
				var mbs:MusicBeatSubstate = cast sub;
				if (mbs.virtualPad != null && out.indexOf(mbs.virtualPad) == -1)
					out.push(mbs.virtualPad);
			}
		}

		// 只留真正在用的：隐藏掉的旧 pad 留在 list 里会抢点击
		out = out.filter(function(p:Dynamic) {
			if (p == null) return false;
			final v = Reflect.field(p, 'visible');
			final a = Reflect.field(p, 'active');
			final e = Reflect.field(p, 'exists');
			return (v == null || v == true) && (a == null || a == true) && (e == null || e == true);
		});

		return out;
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

	/** pad 按钮的 ID 映射到真正的按键。一个按钮只对应一个键。 */
	static function keyFor(id:TouchInputID):Null<FlxKey>
	{
		if (id == TouchInputID.LEFT) return FlxKey.LEFT;
		if (id == TouchInputID.RIGHT) return FlxKey.RIGHT;
		if (id == TouchInputID.UP) return FlxKey.UP;
		if (id == TouchInputID.DOWN) return FlxKey.DOWN;
		if (id == TouchInputID.A) return FlxKey.ENTER;
		if (id == TouchInputID.B) return FlxKey.ESCAPE;
		if (id == TouchInputID.C) return FlxKey.C;

		// 第二套方向键（LEFT_FULL / 双排布局）
		if (id == TouchInputID.LEFT2) return FlxKey.LEFT;
		if (id == TouchInputID.RIGHT2) return FlxKey.RIGHT;
		if (id == TouchInputID.UP2) return FlxKey.UP;
		if (id == TouchInputID.DOWN2) return FlxKey.DOWN;

		// 演奏界面的判定区：这四个 ID 之前没映射，等于整片判定区按不到，
		// 只有屏幕上的虚拟方向键能用（实机上就是「一些按键不能用」）。
		if (id == TouchInputID.NOTE_LEFT) return FlxKey.LEFT;
		if (id == TouchInputID.NOTE_RIGHT) return FlxKey.RIGHT;
		if (id == TouchInputID.NOTE_UP) return FlxKey.UP;
		if (id == TouchInputID.NOTE_DOWN) return FlxKey.DOWN;
		return null;
	}


	/**
	 * 备用命中：自己按 stage 像素 -> 相机逻辑坐标换算，再和按钮矩形比。
	 * `touch.overlaps` 在相机 x/y、zoom、scroll 三者有任何一项不是默认值时会偏，
	 * 选人/暂停这些界面就整片按不到 —— 两条判定取并集，能按到的就不该漏。
	 */
	static function geomHit(btn:TouchButton, touch:FlxTouch, cam:FlxCamera):Bool
	{
		final stW:Float = FlxG.stage.stageWidth;
		final stH:Float = FlxG.stage.stageHeight;
		if (stW <= 0 || stH <= 0) return false;

		final gx = (touch.screenX * FlxG.width / stW - cam.x) / cam.zoom + cam.scroll.x;
		final gy = (touch.screenY * FlxG.height / stH - cam.y) / cam.zoom + cam.scroll.y;

		// 外扩一点：虚拟键在手机上本来就小，边缘按不准
		final pad = 10.0;
		final x1 = btn.x - pad;
		final y1 = btn.y - pad;
		return gx >= x1 && gx <= x1 + btn.width + pad * 2 && gy >= y1 && gy <= y1 + btn.height + pad * 2;
	}

	static function hitTest(pad:Dynamic, touch:FlxTouch):Null<{key:FlxKey, btn:TouchButton}>
	{
		final buttons:Array<TouchButton> = Reflect.field(pad, 'buttons');
		if (buttons == null) return null;

		// 用 Flixel 自带的 overlaps + 按钮所在相机来判定，别自己换算坐标：
		// touch.gameX/gameY 跟着 camGame 缩放漂移，screenX 又和 stage 像素不是一回事，
		// 自己算怎么都会错。按钮画在 virtualPadCam 上，让 Flixel 用同一台相机做命中才是准的。
		final cams:Array<FlxCamera> = Reflect.field(pad, 'cameras');
		final cam:FlxCamera = (cams != null && cams.length > 0 && cams[0] != null) ? cams[0] : FlxG.camera;

		for (btn in buttons)
		{
			// 注意不要用 visible 过滤：演奏界面的判定区（hitbox）是被故意设成不可见的，
			// 它只靠公告矩形接输入。按 visible 过滤等于判定期整片按不到。
			if (btn == null || !btn.exists || !btn.alive) continue;
			if (btn.IDs == null || btn.IDs.length == 0) continue;

			// 三条判定取并集。前两条走 Flixel 的相机换算，第三条直接把按钮投到窗口像素上、
			// 和 touch.screenX/Y 比 —— 这两个数都是窗口像素，是唯一一对不需要我们假设
			// stage 与 FlxG 尺寸关系的量。暂停/选人这些界面的按键之前整片按不动，
			// 就是前两条在缩放过的相机上算偏了；第三条能把它们捞回来。
			var hit:Bool = touch.overlaps(btn, cam) || geomHit(btn, touch, cam);
			if (!hit)
			{
				// getScreenBounds 给的是 stage 坐标（FlxG.width x FlxG.height 那一套），
				// touch.screenX/Y 给的是窗口像素（手机上例如 2400x1080）。
				// 直接把这两个数比大小，屏幕右侧 1/3（>FlxG.width）永远判不中 ——
				// 暂停/选人界面的 A、B 正好画在那儿，于是整片按不动。
				if (screenRect == null) screenRect = flixel.math.FlxRect.get();
				btn.getScreenBounds(screenRect, cam);
				final stW2:Float = (FlxG.stage != null) ? FlxG.stage.stageWidth : FlxG.width;
				final stH2:Float = (FlxG.stage != null) ? FlxG.stage.stageHeight : FlxG.height;
				final kx:Float = (stW2 > 0) ? FlxG.width / stW2 : 1;
				final ky:Float = (stH2 > 0) ? FlxG.height / stH2 : 1;
				// getScreenBounds 到底返回逻辑尺度还是窗口像素尺度，取决于相机与缩放模式，
				// 不能押一种。两个尺度都比一遍，任一命中就算中。
				final rL:Float = screenRect.x, rR:Float = screenRect.right;
				final rT:Float = screenRect.y, rB:Float = screenRect.bottom;
				final sxL:Float = touch.screenX * kx;
				final syL:Float = touch.screenY * ky;
				hit = (sxL >= rL && sxL <= rR && syL >= rT && syL <= rB)
					|| (touch.screenX >= rL && touch.screenX <= rR && touch.screenY >= rT && touch.screenY <= rB);
			}
			if (!hit) continue;

			final key:Null<FlxKey> = keyFor(btn.IDs[0]);
			if (key == null) continue;

			return {key: key, btn: btn};
		}

		return null;
	}

	/** 把 FlxG.mouse 的位置同步到当前手指（都是窗口像素）。 */
	static function syncMouseToTouch():Void
	{
		final list = FlxG.touches.list;
		var t:FlxTouch = null;
		for (touch in list)
		{
			if (touch != null && touch.pressed)
			{
				t = touch;
				break;
			}
		}
		if (t != null)
		{
			// setGlobalScreenPositionUnsafe 是 Flixel 给「模拟指针位置」的官方入口，
			// 收的是窗口像素，和 FlxTouch.screenX/Y 同一坐标系。
			FlxG.mouse.setGlobalScreenPositionUnsafe(t.screenX, t.screenY);
		}
		else
		{
			FlxG.mouse.setGlobalScreenPositionUnsafe(-100000, -100000);
		}
	}

	static function sync():Void
	{
		// MobileUtil.updateInputMethod 会把「keys 有变化」判成键盘操作，然后隐藏整套按键。
		// 我们本来就在往 keys 里写，所以每帧压回触屏。
		@:privateAccess
		MobileUtil.isTouchActive = true;

		// 安卓上 FlxG.mouse 不会跟着手指走：lime 把触摸派发成 mouse 事件，位置却没更新，
		// 鼠标就停在上一次的位置。主菜单那只猫的判定是 FlxG.mouse.overlaps(pink)，
		// 鼠标恰好停在猫身上，于是「按任何地方」都被判成点到了猫 —— 按一次 A 就弹一次彩蛋。
		// 这里每帧把鼠标钉到第一根手指上；没有手指就挪到屏幕外，让 overlaps 必然失败。
		syncMouseToTouch();

		// 选人 / 暂停这两屏交给 SimplePad：纯屏幕矩形命中，只做一次窗口像素 -> 逻辑像素换算，
		// 不再经过 FlxCamera 的 zoom / scroll / getScreenBounds。原来那套在这两屏
		// 画得出、按不动的根子就在那段换算上，已经反复修不干净了。
		if (SimplePad.sync()) return;

		if (muteFrames > 0)
		{
			muteFrames--;
			// 只吞掉「刚按下」，不能整段 return：暂停界面刚弹出的这几帧里
			// 手指正按在 A/B 上，全 return 就等于把这次按下彻底丢掉，
			// 用户看到的就是「暂停之后按键只灵一次、之后全废」。
			for (touch in FlxG.touches.justReleased())
				releaseTouch(touch.touchPointID);
			return;
		}

		final pads:Array<Dynamic> = getActivePads();
		if (pads.length == 0)
		{
			releaseAll();
			clearTouches();
			return;
		}

		// ① 抬起的手指，放掉它按住的键
		for (touch in FlxG.touches.justReleased())
			releaseTouch(touch.touchPointID);

		// ② 新按下的手指：一根手指只认一个按钮，一次按下只产生一次 press
		for (touch in FlxG.touches.justStarted())
		{
			if (touchKeys.exists(touch.touchPointID)) continue;

			var hit = null;
			for (p in pads)
			{
				hit = hitTest(p, touch);
				if (hit != null) break;
			}
			if (hit == null) continue;

			touchKeys.set(touch.touchPointID, hit.key);
			touchButtons.set(touch.touchPointID, hit.btn);
			hit.btn.status = TouchButton.PRESSED;

			final code:Int = cast hit.key;
			if (!keyTouches.exists(code))
			{
				// 同一次点击若被安卓拆成好几个 touch，0.12 秒内不再重复触发同一个键
				final now:Float = FlxG.game.ticks / 1000;
				if (lastPressTime.exists(code) && now - lastPressTime.get(code) < REpress_GUARD)
				{
					touchKeys.remove(touch.touchPointID);
					touchButtons.remove(touch.touchPointID);
					hit.btn.status = TouchButton.NORMAL;
					continue;
				}

				lastPressTime.set(code, now);
				keyTouches.set(code, touch.touchPointID);
				held.set(code, true);
				pressKey(code);
			}
		}
	}

	static function releaseTouch(touchId:Int):Void
	{
		if (!touchKeys.exists(touchId)) return;

		final key:FlxKey = touchKeys.get(touchId);
		touchKeys.remove(touchId);

		final btn = touchButtons.get(touchId);
		if (btn != null && btn.exists) btn.status = TouchButton.NORMAL;
		touchButtons.remove(touchId);

		final code:Int = cast key;
		// 还有别的手指按着同一个键就不放
		var stillHeld:Bool = false;
		for (t in touchKeys.keys())
			if (cast(touchKeys.get(t)) == code) stillHeld = true;

		if (!stillHeld)
		{
			keyTouches.remove(code);
			held.set(code, false);
			releaseKey(code);
		}
	}

	/**
	 * Flixel 的 `FlxInput` 状态机里，`press()` 只把状态推到 JUST_PRESSED，
	 * 要等**一帧后的 `update()`** 才降成 PRESSED。也就是说「press 一次」会让
	 * `FlxG.keys.justPressed.*` 连 2 帧为 true —— 菜单就会走两格。
	 *
	 * 但**绝对不能**手动把 last 同步成 JUST_PRESSED：preUpdate 里 press 之后，
	 * 同一帧紧跟着就会跑 `FlxG.inputs.update()`，那一步看到 last==current==JUST_PRESSED
	 * 会立刻把 current 降成 PRESSED —— 到脚本读 justPressed 时已经是 false。
	 * 演奏界面读 pressed 所以照样能用，选人/暂停读 justPressed 就整片按不动。
	 * 这里只调 press()，剩下的交给 Flixel 自己的状态机。
	 */
	static function pressKey(code:Int):Void
	{
		var input:Dynamic = @:privateAccess FlxG.keys._keyListMap.get(code);
		if (input == null) return;

		input.press();
	}

	/** 同理：release() 之后把 last 同步成 JUST_RELEASED，justReleased 也只占 1 帧。 */
	static function releaseKey(code:Int):Void
	{
		var input:Dynamic = @:privateAccess FlxG.keys._keyListMap.get(code);
		if (input == null) return;

		input.release();
	}
}
#end
