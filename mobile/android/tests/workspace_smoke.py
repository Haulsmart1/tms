"""Host-JVM picker regression; no SDK, network, credentials or device required.
Run: python3 mobile/android/tests/workspace_smoke.py (JDK 17).
Stubs model only the calls exercised here, not actual Android behaviour.
"""
from pathlib import Path
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parents[1] / 'app/src/main/java/cloud/tmswizard/mobile/WorkspaceActivity.java'
STUBS = {
    'cloud/tmswizard/mobile/BuildConfig.java': 'package cloud.tmswizard.mobile; public class BuildConfig { public static String WORKSPACE_ORIGIN, APPLICATION_ID; }',
    'android/os/Bundle.java': 'package android.os; public class Bundle {}',
    'android/os/Build.java': 'package android.os; public class Build { public static class VERSION { public static int SDK_INT; } public static class VERSION_CODES { public static final int R=30; } }',
    'android/content/ActivityNotFoundException.java': 'package android.content; public class ActivityNotFoundException extends RuntimeException {}',
    'android/net/Uri.java': 'package android.net; public class Uri { private final String value; private Uri(String s){value=s;} public static Uri parse(String s){return new Uri(s);} public String toString(){return value;} }',
    'android/content/Intent.java': 'package android.content; public class Intent { public final Class<?> target; public android.net.Uri data; public Intent(Object c, Class<?> t){target=t;} public void setData(android.net.Uri d){data=d;} }',
    'android/graphics/Insets.java': 'package android.graphics; public class Insets { public final int left,top,right,bottom; public Insets(int l,int t,int r,int b){left=l;top=t;right=r;bottom=b;} }',
    'android/view/WindowInsets.java': 'package android.view; public class WindowInsets { public static class Type { public static int systemBars(){return 1;} public static int displayCutout(){return 2;} } public android.graphics.Insets getInsets(int mask){if(mask!=3)throw new AssertionError("inset mask");return new android.graphics.Insets(1,2,3,4);} }',
    'android/view/View.java': '''package android.view;
public class View {
 public interface Click { void call(View v); }
 public interface Inset { WindowInsets call(View v,WindowInsets i); }
 public Click click; public Inset inset; public boolean enabled=true,fits=true;
 public int l=10,t=20,r=30,b=40,requests;
 public void setOnClickListener(Click c){click=c;}
 public void setEnabled(boolean e){enabled=e;}
 public int getPaddingLeft(){return l;} public int getPaddingTop(){return t;}
 public int getPaddingRight(){return r;} public int getPaddingBottom(){return b;}
 public void setPadding(int a,int c,int d,int e){l=a;t=c;r=d;b=e;}
 public void setFitsSystemWindows(boolean f){fits=f;}
 public void setOnApplyWindowInsetsListener(Inset i){inset=i;}
 public void requestApplyInsets(){requests++;}
}''',
    'android/app/Activity.java': '''package android.app;
public class Activity {
 public final android.view.View[] views={new android.view.View(),new android.view.View(),new android.view.View()};
 public android.content.Intent last; public RuntimeException failure; public int starts;
 protected void onCreate(android.os.Bundle b){} protected void onResume(){}
 public String getPackageName(){return cloud.tmswizard.mobile.BuildConfig.APPLICATION_ID;}
 public void setContentView(int id){} public android.view.View findViewById(int id){return views[id];}
 public void startActivity(android.content.Intent i){starts++;if(failure!=null)throw failure;last=i;}
}''',
    'android/widget/Toast.java': 'package android.widget; public class Toast { public static final int LENGTH_LONG=1; public static int shown; public static Toast makeText(Object c,CharSequence s,int d){return new Toast();} public void show(){shown++;} }',
    'com/google/androidbrowserhelper/trusted/LauncherActivity.java': 'package com.google.androidbrowserhelper.trusted; public class LauncherActivity {}',
    'cloud/tmswizard/mobile/R.java': 'package cloud.tmswizard.mobile; public class R { public static class layout { public static final int workspace_picker=0; } public static class id { public static final int workspace_picker=0,open_driver=1,open_warehouse=2; } }',
}
HARNESS = '''package cloud.tmswizard.mobile;
import android.os.Build;
import android.os.Bundle;
import android.view.WindowInsets;
import android.widget.Toast;
import android.content.ActivityNotFoundException;
import com.google.androidbrowserhelper.trusted.LauncherActivity;
public class Smoke {
 static int count;
 static void check(boolean ok,String name){if(!ok)throw new AssertionError(name);count++;}
 static WorkspaceActivity open(int sdk){Build.VERSION.SDK_INT=sdk;WorkspaceActivity a=new WorkspaceActivity();a.onCreate(new Bundle());a.onResume();return a;}
 static boolean enabled(WorkspaceActivity a){return a.views[1].enabled&&a.views[2].enabled;}
 static void click(WorkspaceActivity a,int id){a.views[id].click.call(a.views[id]);}
 public static void main(String[] args){
  for(String origin:new String[]{"https://tmswizard.cloud","https://tms-isolated.invalid","https://synthetic.example.test"}){
   BuildConfig.WORKSPACE_ORIGIN=origin;
   BuildConfig.APPLICATION_ID=origin.equals("https://tmswizard.cloud")?"cloud.tmswizard.mobile":"cloud.tmswizard.mobile.isolated";
  for(int sdk:new int[]{24,29,30,35,36}){
   WorkspaceActivity a=open(sdk);
   check(enabled(a),"initial buttons "+sdk);
   if(origin.equals("https://tms-isolated.invalid")){
    int before=Toast.shown;
    click(a,1);check(a.starts==0&&a.last==null,"unconfigured driver blocked");
    click(a,2);check(a.starts==0&&a.last==null,"unconfigured warehouse blocked");
    check(Toast.shown==before+2,"configuration feedback");
    check(enabled(a),"unconfigured picker not stuck");
    a.onResume();click(a,1);
    check(a.starts==0&&Toast.shown==before+3,"resume cannot bypass configuration guard");
   }else{
   click(a,1);
   check(a.starts==1&&a.last.target==LauncherActivity.class,"explicit launch");
   check(a.last.data.toString().equals(origin+"/driver/dashboard"),"driver URL");
   check(!a.views[1].enabled&&!a.views[2].enabled,"both disabled");
   click(a,2);check(a.starts==1,"duplicate callback blocked");
   a.onResume();check(enabled(a),"resume restores buttons");
   click(a,2);check(a.starts==2&&a.last.data.toString().equals(origin+"/warehouse"),"warehouse URL");
   a.onResume();
   for(RuntimeException e:new RuntimeException[]{new ActivityNotFoundException(),new SecurityException()}){
    int before=Toast.shown;a.failure=e;click(a,1);
    check(enabled(a),"failure unlocks buttons");check(Toast.shown==before+1,"failure feedback");
    a.failure=null;int starts=a.starts;click(a,2);check(a.starts==starts+1,"retry launches");a.onResume();
   }
   }
   var v=a.views[0];
   if(sdk>=30){
    check(!v.fits&&v.inset!=null&&v.requests==1,"insets installed");
    WindowInsets in=new WindowInsets();check(v.inset.call(v,in)==in,"insets propagated");
    check(v.l==11&&v.t==22&&v.r==33&&v.b==44,"safe padding");
    v.inset.call(v,in);check(v.l==11&&v.t==22&&v.r==33&&v.b==44,"redispatch not cumulative");
   }else{check(v.fits&&v.inset==null&&v.requests==0,"legacy inset path");}
  }
  }
  String[] packages = {"cloud.tmswizard.mobile", "cloud.tmswizard.mobile.isolated", "unknown", null};
  String[] origins = {"https://tmswizard.cloud", "https://preview.tmswizard.cloud", "https://tms-isolated.invalid", "https://synthetic.example.test", "http://synthetic.example.test", "https://synthetic.example.test/", "https://synthetic.example.test:443", "https://user@synthetic.example.test", "https://synthetic.example.test?q=x", "https://synthetic.example.test#x", "https://TMSWIZARD.cloud", "https://tmswizard.cloud.", "", null};
  for(int i=0;i<packages.length;i++) for(int j=0;j<origins.length;j++) {
   boolean allowed=(i==0 && j==0)||(i==1 && j==3);
   BuildConfig.APPLICATION_ID=packages[i];BuildConfig.WORKSPACE_ORIGIN=origins[j];
   check(WorkspaceActivity.mayOpenWorkspace(packages[i],origins[j])==allowed,"origin decision");
   WorkspaceActivity a=open(36);int before=Toast.shown;
   click(a,1);check(a.starts==(allowed?1:0),"driver launch gate");
   a.onResume();click(a,2);check(a.starts==(allowed?2:0),"warehouse launch gate");
   check(Toast.shown==before+(allowed?0:2),"configuration feedback");
  }
  System.out.println(count+" host-JVM checks passed (not Android device tests)");
 }
}'''

if __name__ == '__main__':
    with tempfile.TemporaryDirectory(prefix='tms-picker-') as directory:
        root = Path(directory)
        files = dict(STUBS, **{'cloud/tmswizard/mobile/Smoke.java': HARNESS})
        for name, content in files.items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding='utf-8')
        output = root / 'classes'
        subprocess.run(['javac', '-d', str(output), str(SOURCE), *map(str, root.rglob('*.java'))], check=True)
        subprocess.run(['java', '-cp', str(output), 'cloud.tmswizard.mobile.Smoke'], check=True)
