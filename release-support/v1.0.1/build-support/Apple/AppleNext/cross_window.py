"""Supply windows in cross builds where Interface Builder is unavailable."""
from pathlib import Path

def stage(runner, target, tmp):
    sources=sorted(runner.glob('*.swift'))
    name='SceneDelegate.swift' if target=='ios' else 'AppDelegate.swift'
    original=runner/name
    text=original.read_text()
    if target=='ios':
        marker='class SceneDelegate: FlutterSceneDelegate {'
        body="""
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    guard let windowScene = scene as? UIWindowScene else { return }
    let host = UIWindow(windowScene: windowScene)
    host.rootViewController = FlutterViewController(project: nil, nibName: nil, bundle: nil)
    self.window = host
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    host.makeKeyAndVisible()
  }
"""
    else:
        marker='class AppDelegate: FlutterAppDelegate {'
        body="""
  private var avsWindow: NSWindow?
  override func applicationDidFinishLaunching(_ notification: Notification) {
    let controller = FlutterViewController()
    let host = NSWindow(contentRect: NSMakeRect(0, 0, 1280, 800),
                        styleMask: [.titled, .closable, .miniaturizable, .resizable],
                        backing: .buffered, defer: false)
    host.title = "ArticleVideo Studio Next"
    host.contentViewController = controller
    host.isReleasedWhenClosed = false
    avsWindow = host
    mainFlutterWindow = host
    RegisterGeneratedPlugins(registry: controller)
    super.applicationDidFinishLaunching(notification)
    host.center()
    host.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }
"""
    if text.count(marker)!=1 or 'func scene(' in text or 'func applicationDidFinishLaunching(' in text:
        raise ValueError('Unexpected Flutter launcher template')
    staged=tmp/name
    staged.write_text(text.replace(marker,marker+body))
    return [staged if p==original else p for p in sources]
