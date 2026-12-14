// One circular finger drag on a connected phone, injected as `adb shell input`
// does, at 120 moves a second. Run on the phone by `app_process`; see README.md.
// Arguments, in device pixels and seconds:
//   centreX centreY radius seconds secondsPerTurn
import android.os.SystemClock;
import android.view.InputDevice;
import android.view.InputEvent;
import android.view.MotionEvent;
import java.lang.reflect.Method;

public class Circle {
    public static void main(String[] args) throws Exception {
        float cx = Float.parseFloat(args[0]), cy = Float.parseFloat(args[1]), r = Float.parseFloat(args[2]);
        double seconds = Double.parseDouble(args[3]), perTurn = Double.parseDouble(args[4]);
        Class<?> manager = Class.forName("android.hardware.input.InputManager");
        Object im = manager.getMethod("getInstance").invoke(null);
        Method inject = manager.getMethod("injectInputEvent", InputEvent.class, int.class);
        long down = SystemClock.uptimeMillis();
        send(inject, im, down, MotionEvent.ACTION_DOWN, cx + r, cy);
        long start = System.nanoTime(), period = 1_000_000_000L / 120;
        int moves = 0;
        double t = 0;
        while (t < seconds) {
            long next = start + (moves + 1) * period, wait = next - System.nanoTime();
            if (wait > 0) Thread.sleep(wait / 1_000_000, (int) (wait % 1_000_000));
            t = (System.nanoTime() - start) / 1e9;
            double a = 2 * Math.PI * t / perTurn;
            send(inject, im, down, MotionEvent.ACTION_MOVE, (float) (cx + r * Math.cos(a)), (float) (cy - r * Math.sin(a)));
            moves++;
        }
        double a = 2 * Math.PI * t / perTurn;
        send(inject, im, down, MotionEvent.ACTION_UP, (float) (cx + r * Math.cos(a)), (float) (cy - r * Math.sin(a)));
        System.out.println("moves=" + moves + " seconds=" + t);
    }

    private static void send(Method inject, Object im, long down, int action, float x, float y) throws Exception {
        MotionEvent e = MotionEvent.obtain(down, SystemClock.uptimeMillis(), action, x, y, 0);
        e.setSource(InputDevice.SOURCE_TOUCHSCREEN);
        inject.invoke(im, e, 0);
        e.recycle();
    }
}
