import AppKit
import WebKit
import UserNotifications
import CryptoKit
import ServiceManagement

let facebook=URL(string:"https://www.facebook.com/messages/")!
let prefs=UserDefaults.standard
let messenger=URL(string:"https://www.messenger.com/")!
let messengerHosts=["www.messenger.com","messenger.com"]
var home:URL {prefs.bool(forKey:"standaloneMessenger") ? messenger:facebook}
func hashID(_ key:String)->String{SHA256.hash(data:Data(key.utf8)).map{String(format:"%02x",$0)}.joined()}
func chat(_ raw:String, base:URL=home)->URL?{
 let path=raw.hasPrefix("/messages/") ? raw : "/messages"+raw
 guard path.range(of:"^/messages/(e2ee/)?t/[a-zA-Z0-9_-]+$",options:.regularExpression) != nil else{return nil}
 return base.appendingPathComponent(String(path.dropFirst("/messages/".count)))
}
func trusted(_ u:URL)->Bool{
 u.scheme=="https" && u.user==nil && u.password==nil && ["www.facebook.com","facebook.com","m.facebook.com","accountscenter.facebook.com","www.messenger.com","messenger.com"].contains(u.host ?? "") && (u.port ?? 443)==443
}
final class App:NSObject,NSApplicationDelegate,NSWindowDelegate,WKUIDelegate,WKNavigationDelegate,WKScriptMessageHandler,UNUserNotificationCenterDelegate,WKDownloadDelegate{
 var badgeGate=BadgeGate()
 var fallbackCount=0
 var win:NSWindow!, web:WKWebView!, status:NSStatusItem?
 var popups=[NSWindow]()
 let center=UNUserNotificationCenter.current()
 var count=0, retries=0, loaded=0, linked=0
 var foregroundRequests=0
 var mutedCount=0
 var incomingCount=0
 var testCount=0

 var notificationStatus="No notifications sent this session"
 var alertPaths=[String:String]()
 var pendingClick:(url:URL,when:TimeInterval)?
 var lastAlert=[String:Date]()
 var latestRead=Set<String>()
 let fixture=CommandLine.arguments.contains("--fixture") || Bundle.main.bundleIdentifier=="com.geniescale.marsul.fixture"
 var earlyBarPassed=false
 var fixtureURLs=[String]()
 var logText=""
 func trace(_ str:String){
  guard fixture else{return}
  logText+=str+"\n"
  try? Data(logText.utf8).write(to:FileManager.default.temporaryDirectory.appendingPathComponent("Marsul-Fixture-1A92.log"),options:.atomic)
 }
 var start=home
 func applicationDidFinishLaunching(_ n:Notification){
  prefs.register(defaults:["alerts":true,"badge":true,"sound":true,"menu":true,"zoom":1.0])
  prefs.removeObject(forKey:"seen")
  center.delegate=self
  let config=WKWebViewConfiguration(), world=WKContentWorld.world(name:"Marsul")
  if fixture {config.websiteDataStore = .nonPersistent()}
  // Let the offline test exercise the native popup guard even for scripted clicks.
  config.preferences.javaScriptCanOpenWindowsAutomatically=fixture
  config.preferences.inactiveSchedulingPolicy = .none
  config.preferences.isElementFullscreenEnabled=true
  // Keep Facebook's client-side router from swallowing ordinary links.
  // Leave the default anchor action intact so WebKit applies our URL policy.
  let links = #"""
  (() => {
    const inbox = () => /^(www\.|m\.)?facebook\.com$/.test(location.hostname)
      ? /^\/messages(?:\/|$)/.test(location.pathname)
      : /^(www\.)?messenger\.com$/.test(location.hostname);
    function route(event) {
      if (!inbox() || event.defaultPrevented) return;
      const anchor = event.composedPath().find(el => el.matches?.('a[href]:not([download])'));
      if (!anchor) return;
      let url;
      try {url = new URL(anchor.getAttribute('href'), document.baseURI)} catch {return}
      // Only the isolated main-frame listener can authorize an external launch.
      if (event.isTrusted && event.button <= 1 && /^(https?:|mailto:)$/.test(url.protocol)) {
        window.webkit.messageHandlers.inbox.postMessage({linkIntent:url.href});
      }
      if (!/^https?:$/.test(url.protocol) || !/(^|\.)(facebook\.com|fb\.watch|fb\.com)$/.test(url.hostname)) return;
      if (/^\/(messages|login|checkpoint|recover|two_step_verification|dialog|privacy|ajax|videochat|messenger|call)(?:\/|$|\.php)/.test(url.pathname)) return;
      event.stopImmediatePropagation();
    }
    window.addEventListener('click', route, true);
    window.addEventListener('auxclick', route, true);
  })();
  """#
  config.userContentController.addUserScript(WKUserScript(source:links,injectionTime:.atDocumentStart,forMainFrameOnly:true,in:world))
  var js=try! String(contentsOf:Bundle.main.url(forResource:"Monitor",withExtension:"js")!,encoding:.utf8)
  if fixture{

   js="const report=(s)=>window.webkit.messageHandlers.inbox.postMessage(String(s));window.addEventListener('error',e=>report(e.message));report(location.href);document.addEventListener('DOMContentLoaded',()=>report('earlyBar='+document.documentElement.dataset.earlyBar));try{"+js+"}catch(e){report(e.message)}"
  }
  config.userContentController.add(self,contentWorld:world,name:"inbox")
  config.userContentController.addUserScript(WKUserScript(source:js,injectionTime:.atDocumentStart,forMainFrameOnly:true,in:world))
  win=make(config);web=win.contentView as? WKWebView
  if !fixture{installCompactWindow()}
  win.setFrameAutosaveName("MarsulMain")
  web.pageZoom=prefs.double(forKey:"zoom")
  menus();show()
  if fixture{
   trace("start");win.title="Marsul • Testing a simulated inbox…"
   web.loadHTMLString("""
   <title>Messenger | Facebook</title><div role="banner">Facebook</div><div data-pagelet="BlueBar">Logo</div>
   <script>
   // Check during HTML parsing, before DOMContentLoaded or any deferred scan.
   const hidden = [...document.querySelectorAll('[role=banner],[data-pagelet=BlueBar]')]
     .every(el => getComputedStyle(el).display === 'none');
   document.documentElement.dataset.earlyBar = hidden && document.readyState === 'loading' ? 'passed' : 'failed';
   </script>
   <div role="navigation"><div role="row"><a href="/messages/e2ee/t/123/"><span class="xlyipyv"><svg class="x14rh7hd" width="10" height="10"></svg>Mina</span><div class="xi81zsa"><span id="body">Old</span></div> · now<div role="button"><i class="x1spa7qu"></i></div></a></div></div>
   <a id="reel" href="/reel/123?test=1"><span>Link</span></a>
   <a id="post" target="_blank" href="https://m.facebook.com/share/p/abc/">Post</a>
   <script>
   document.addEventListener('click', e => e.preventDefault());
   setTimeout(()=>document.querySelector('#reel span').click(),300);
   setTimeout(()=>document.querySelector('#post').click(),600);
   </script>
   <script>setTimeout(()=>document.getElementById('body').textContent='Fresh',7200)</script>
   """,baseURL:facebook)
   DispatchQueue.main.asyncAfter(deadline:.now()+15){self.trace("timeout");exit(2)}
   return
  }
  go(start)
  if prefs.bool(forKey:"alerts"){authorize()}

 }
 func make(_ config:WKWebViewConfiguration)->NSWindow{
  let w=WKWebView(frame:NSRect(x:0,y:0,width:1150,height:760),configuration:config)
  w.uiDelegate=self;w.navigationDelegate=self;w.allowsBackForwardNavigationGestures=true;w.allowsMagnification=true
  w.customUserAgent="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
  let p=NSWindow(contentRect:w.frame,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
  p.title="Marsul";p.contentView=w;p.minSize=NSSize(width:720,height:480)
  p.isReleasedWhenClosed=false;p.delegate=self;p.center()
  return p
 }
 @objc func show(){NSApp.activate(ignoringOtherApps:true);win?.deminiaturize(nil);win?.makeKeyAndOrderFront(nil)}
 func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{show();return true}
 func windowShouldClose(_ sender:NSWindow)->Bool{if sender===win{sender.orderOut(nil);return false};return true}
 func windowWillClose(_ n:Notification){popups.removeAll{$0 === n.object as? NSWindow}}
 func go(_ u:URL){start=u;web?.load(URLRequest(url:u))}
 func message(_ s:String){let a=NSAlert();a.messageText="Marsul";a.informativeText=s;a.beginSheetModal(for:win)}
 func authorize(_ test:Bool=false){
  center.requestAuthorization(options:[.alert,.sound,.badge]){ok,error in DispatchQueue.main.async{
   if ok && test{
    self.notificationStatus="Testing inbox detection…"
    self.web.evaluateJavaScript("globalThis.marsulTestIncoming()",in:nil,in:WKContentWorld.world(name:"Marsul")){result in
     if case .failure = result{self.message("Open the Messenger inbox and retry the notification test.")}
    }
   }
   if !ok && test{self.show();self.message(error?.localizedDescription ?? "Allow alerts in System Settings → Notifications → Marsul.")}
  }}
 }
 func notify(_ path:String,_ name:String,_ body:String){

  let c=UNMutableNotificationContent()
  c.interruptionLevel = .active
  c.title=name;c.body=body
  // Keep conversation paths local. Expired tokens open the inbox.
  let token=UUID().uuidString
  if alertPaths.count>=256,let first=alertPaths.keys.first {alertPaths.removeValue(forKey:first)}
  alertPaths[token]=path
  c.userInfo=["route":token]
  if prefs.bool(forKey:"sound"){c.sound = .default}
  let id=hashID(path)
  c.threadIdentifier=id
  // A new request identifier allows a new banner for a second message in the same thread.
  let request=UNNotificationRequest(identifier:UUID().uuidString,content:c,trigger:nil)
  lastAlert[id]=Date()
  center.add(request){error in DispatchQueue.main.async{
   if let error{
    self.alertPaths.removeValue(forKey:token)
    self.notificationStatus=error.localizedDescription
    if path=="row:test"{self.message(error.localizedDescription)}
    return
   }
   self.notificationStatus="Submitted to macOS"
   self.center.getDeliveredNotifications{items in
    let old=items.filter{$0.request.content.threadIdentifier==id && $0.request.identifier != request.identifier && $0.date < Date().addingTimeInterval(-1)}
    self.center.removeDeliveredNotifications(withIdentifiers:old.map{$0.request.identifier})
   }
   DispatchQueue.main.asyncAfter(deadline:.now()+1.2){
    self.center.getDeliveredNotifications{items in
     if items.contains(where:{$0.request.identifier==request.identifier}){
      DispatchQueue.main.async{self.notificationStatus="Delivered to Notification Center"}
     }
    }
   }
  }}
 }
 func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler done:@escaping(UNNotificationPresentationOptions)->Void){// Let macOS present foreground alerts exactly as it does for background alerts.
  done([.banner,.sound,.list])
  DispatchQueue.main.async { self.foregroundRequests+=1 }
 }
 func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,withCompletionHandler done:@escaping()->Void){
  let token=response.notification.request.content.userInfo["route"] as? String ?? ""
  DispatchQueue.main.async{
   self.show()
   let path=self.alertPaths.removeValue(forKey:token) ?? "inbox"
   if let u=chat(path,base:self.activeSite){self.go(u)}else if path != "row:test"{self.go(home)}
   done()
  }
 }
 func userContentController(_ c:WKUserContentController,didReceive m:WKScriptMessage){
  if fixture, m.body as? String=="earlyBar=passed"{earlyBarPassed=true}
  if fixture {trace("received \(m.frameInfo.securityOrigin.host) \(m.body)") }
  guard m.webView===web,m.frameInfo.isMainFrame,(messengerHosts+["www.facebook.com"]).contains(m.frameInfo.securityOrigin.host),m.frameInfo.securityOrigin.protocol=="https",
   [0,443].contains(m.frameInfo.securityOrigin.port),let d=m.body as? [String:Any] else{return}
  if let raw=d["linkIntent"] as? String,let url=URL(string:raw){
   pendingClick=(url,ProcessInfo.processInfo.systemUptime)
   return
  }
  guard let total=d["count"] as? Int,let rows=d["alerts"] as? [[String:Any]] else{return}
  if fixture{
   if total != 1{exit(3)}
   if let r=rows.first{
    guard r["body"] as? String=="Fresh",count==1, r["id"] as? String=="/messages/e2ee/t/123" else{exit(4)}
    guard earlyBarPassed else {trace("Startup banner check failed");exit(6)}
    guard fixtureURLs == ["/reel/123", "/share/p/abc"] else {trace("Link test failed: \(fixtureURLs)");exit(5)}
    win.title="Marsul • WebKit test passed"
    trace("PASS")
    exit(0)
   }
   count=total;return
  }
  let testing=d["test"] as? Bool == true
  if !testing {
  loaded=d["loaded"] as? Int ?? 0;linked=d["linked"] as? Int ?? 0
  let candidates=(d["unreadIDs"] as? [String] ?? [])
  let muted=Set(d["mutedIDs"] as? [String] ?? [])
  mutedCount=muted.count
  badgeGate.markRead(d["read"] as? [String] ?? [])
  let fallback=badgeGate.observe(total:total,loaded:loaded,ids:candidates,muted:muted,hasEvent:!rows.isEmpty)
  if let fallback {
   fallbackCount+=1;incomingCount+=1
   if prefs.bool(forKey:"alerts"){notify(fallback,"Marsul","New message on Messenger")}
  }
  count=total;badge()
  let read=Set((d["read"] as? [String] ?? []).map(hashID))
  let newlyRead=read.subtracting(latestRead)
  latestRead=read
  if !newlyRead.isEmpty{
   DispatchQueue.main.asyncAfter(deadline:.now()+6){
    let clear=self.latestRead.intersection(newlyRead).filter{Date().timeIntervalSince(self.lastAlert[$0] ?? .distantPast)>5}
    self.center.getDeliveredNotifications{items in
     let ids=items.filter{clear.contains($0.request.content.threadIdentifier) || clear.contains($0.request.identifier)}.map{$0.request.identifier}
     if !ids.isEmpty{self.center.removeDeliveredNotifications(withIdentifiers:ids)}
    }
   }
  }
  }
  for r in rows {
   guard let id=r["id"] as? String,(chat(id) != nil || id.hasPrefix("row:")),let name=r["name"] as? String,let body=r["body"] as? String else{continue}
   if !testing && badgeGate.suppressesFollowUp(id){continue}
   if testing{testCount+=1}else{incomingCount+=1}
   guard prefs.bool(forKey:"alerts") else{
    notificationStatus="Notifications turned off in Marsul"
    if testing{message("Enable Notifications in the Marsul menu.")}
    continue
   }
   if testing{notify(id,"Marsul","Incoming message test passed.");continue}
   let preview=prefs.bool(forKey:"preview") && !body.isEmpty
   notify(id,preview ? name:"Marsul",preview ? body:"New message on Messenger")
  }
 }
 func badge(){
  let label=count>99 ? "99+":String(count)
  NSApp.dockTile.badgeLabel=count>0 && prefs.bool(forKey:"badge") ? label:nil
  status?.button?.title=count>0 ? " "+label:""
  win.title=count>0 ? "Marsul  ·  \(count) unread":"Marsul"

 }

 @discardableResult func item(_ m:NSMenu,_ t:String,_ a:Selector,_ key:String="")->NSMenuItem{
  let i=m.addItem(withTitle:t,action:a,keyEquivalent:key)
  if responds(to:a){i.target=self};return i
 }
 func options(_ m:NSMenu){
  m.addItem(.separator())
  for (k,t) in [("alerts","Notifications"),("preview","Show Sender and Preview"),("sound","Notification Sound"),("badge","Dock Badge"),("menu","Show in Menu Bar"),("login","Open at Login")]{
   let i=item(m,t,#selector(toggle(_:)));i.representedObject=k
   i.state=(k=="login" ? SMAppService.mainApp.status == .enabled:prefs.bool(forKey:k)) ? .on:.off
  }
  m.addItem(.separator());item(m,"Inbox Status…",#selector(inboxStatus));item(m,"Test Notification",#selector(test));item(m,"Test Badge Fallback",#selector(testBadge));item(m,"Clear Notifications",#selector(clear))
 }
 @objc func inboxStatus(){
  show()
  center.getNotificationSettings{settings in
   let enabled=settings.authorizationStatus == .authorized && settings.alertSetting == .enabled && settings.alertStyle != .none
   DispatchQueue.main.async {
    let info=self.loaded>0 ? "\(self.loaded) chats loaded · \(self.count) unread\n\(self.linked) linked · \(self.mutedCount) muted" : "Waiting for the Messenger chat list. Open Inbox with ⌘1 or reload with ⌘R."
    let prefs=UserDefaults.standard
    self.message(info+"\n\n"+(enabled ? "macOS banners or alerts enabled":"Check notification permissions in System Settings.")+"\n"+"Marsul alerts: "+(prefs.bool(forKey:"alerts") ? "on":"off")+"\nIncoming events: \(self.incomingCount) · Badge fallback: \(self.fallbackCount) · Tests: \(self.testCount)\nNative foreground requests: \(self.foregroundRequests)\n"+self.notificationStatus)
   }
  }
 }
 @objc func test(){authorize(true)}
 @objc func testBadge(){
  var gate=BadgeGate()
  _=gate.observe(total:0,loaded:1,ids:[],muted:[],hasEvent:false)
  guard let path=gate.observe(total:1,loaded:1,ids:["row:test"],muted:[],hasEvent:false) else{
   message("Unread count test failed.");return
  }
  guard prefs.bool(forKey:"alerts") else{message("Enable Notifications in the Marsul menu.");return}
  testCount+=1
  notify(path,"Marsul","Badge fallback test passed.")
 }
 @objc func clear(){alertPaths.removeAll();center.removeAllDeliveredNotifications();center.removeAllPendingNotificationRequests()}
 @objc func toggle(_ i:NSMenuItem){
  guard let k=i.representedObject as? String else{return}
  if k=="login"{
   do{if SMAppService.mainApp.status == .enabled {try SMAppService.mainApp.unregister()}else{try SMAppService.mainApp.register();if SMAppService.mainApp.status == .requiresApproval{SMAppService.openSystemSettingsLoginItems()}}}
   catch{show();message(error.localizedDescription)}
  }else{
   prefs.set(!prefs.bool(forKey:k),forKey:k)
   if k=="alerts" && prefs.bool(forKey:k){authorize()}
  }
  DispatchQueue.main.async{self.menus()}
 }
 func menus(){
  let bar=NSMenu()
  func menu(_ title:String)->NSMenu{let m=NSMenu(title:title);bar.addItem(withTitle:title,action:nil,keyEquivalent:"").submenu=m;return m}
  let a=menu("Marsul")
  item(a,"About Marsul",#selector(NSApplication.orderFrontStandardAboutPanel(_:)))
  options(a);a.addItem(.separator());item(a,"Hide Marsul",#selector(NSApplication.hide(_:)),"h");item(a,"Quit Marsul",#selector(NSApplication.terminate(_:)),"q")
  let f=menu("Chat")
  item(f,"Inbox",#selector(inbox),"1");item(f,"New Message",#selector(compose),"n");item(f,"Open in Browser",#selector(browser),"b");item(f,"Close Window",#selector(NSWindow.performClose(_:)),"w")
  item(f,"Search Chats",#selector(searchChats),"f")
  let e=menu("Edit")
  for (t,k) in [("Undo","z"),("Redo","Z"),("Cut","x"),("Copy","c"),("Paste","v"),("Select All","a")]{item(e,t,NSSelectorFromString(t=="Select All" ? "selectAll:":t.lowercased()+":"),k)}
  let v=menu("View")
  let site=item(v,"Use Messenger.com Instead",#selector(toggleSite(_:)))
  site.state=prefs.bool(forKey:"standaloneMessenger") ? .on : .off
  v.addItem(.separator())
  item(v,"Back",#selector(back),"[");item(v,"Forward",#selector(forward),"]");item(v,"Reload",#selector(reloadPage),"r")
  for (t,k,x) in [("Zoom In","=",1),("Zoom Out","-",-1),("Actual Size","0",0)]{item(v,t,#selector(zoom(_:)),k).tag=x}
  item(v,"Toggle Full Screen",#selector(NSWindow.toggleFullScreen(_:)),"f").keyEquivalentModifierMask=[.command,.control]
  let w=menu("Window");item(w,"Show Marsul",#selector(show),"2");item(w,"Minimize",#selector(NSWindow.performMiniaturize(_:)),"m")
  NSApp.mainMenu=bar;NSApp.windowsMenu=w
  if let status{NSStatusBar.system.removeStatusItem(status);self.status=nil}
  if prefs.bool(forKey:"menu") && !fixture{
   status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
   status?.button?.image=NSImage(systemSymbolName:"bubble.left.and.bubble.right.fill",accessibilityDescription:"Marsul")
   status?.button?.imagePosition = .imageLeading
   let m=NSMenu();item(m,"Show Marsul",#selector(show));options(m);m.addItem(.separator());item(m,"Quit Marsul",#selector(NSApplication.terminate(_:)),"q")
   status?.menu=m
  }
  badge()
 }
 var activeSite:URL {
  if let u=web?.url {
   if messengerHosts.contains(u.host ?? ""){return messenger}
   if u.host=="www.facebook.com" && u.path.hasPrefix("/messages"){return facebook}
  }
  return home
 }
 @objc func toggleSite(_ item:NSMenuItem){
  let standalone = !prefs.bool(forKey:"standaloneMessenger")
  prefs.set(standalone,forKey:"standaloneMessenger")
  item.state=standalone ? .on:.off
  inbox()
 }
 @objc func inbox(){show();go(home)}
 @objc func compose(){show();go(activeSite.appendingPathComponent("new/"))}
 @objc func browser(){NSWorkspace.shared.open(web.url.flatMap{chat($0.path,base:activeSite)} ?? activeSite)}
 @objc func back(){web.goBack()}
 @objc func forward(){web.goForward()}
 @objc func reloadPage(){if web.url==nil{go(home)}else{web.reload()}}
 @objc func zoom(_ i:NSMenuItem){web.pageZoom=i.tag==0 ? 1:min(2,max(0.7,web.pageZoom+Double(i.tag)/10));prefs.set(web.pageZoom,forKey:"zoom")}

 func webView(_ w:WKWebView,decidePolicyFor a:WKNavigationAction,decisionHandler done:@escaping(WKNavigationActionPolicy)->Void){
  guard let u=a.request.url else{done(.cancel);return}
  let mainTarget=a.targetFrame?.isMainFrame != false
  let intent=pendingClick
  if mainTarget {pendingClick=nil}
  let clicked=mainTarget && a.sourceFrame.isMainFrame && w===web &&
   intent?.url==u && ProcessInfo.processInfo.systemUptime-(intent?.when ?? 0)<2 &&
   u.user==nil && u.password==nil && a.request.httpMethod=="GET"
  if !mainTarget {
   let h=u.host?.lowercased() ?? ""
   let frameHost=["facebook.com","messenger.com","fbcdn.net"].contains{h==$0 || h.hasSuffix("."+$0)}
   let https=u.scheme=="https" && (u.port ?? 443)==443 && u.user==nil && u.password==nil
   let blank=["about:blank","about:srcdoc"].contains(u.absoluteString)
   done(blank || (https && frameHost) ? .allow:.cancel)
   return
  }
  let host=u.host?.lowercased() ?? ""
  let isFacebook=["facebook.com","fb.watch","fb.com"].contains{host==$0 || host.hasSuffix("."+$0)}
  let section=String(u.path.split(separator:"/").first ?? "").lowercased()
  let internalRoute=trusted(u) && ["messages","login","login.php","checkpoint","recover","two_step_verification","dialog","privacy","ajax","videochat","messenger","call","accounts","logout.php","device-based","auth_platform","security"].contains(section)
  let fromInbox=w.url.map{messengerHosts.contains($0.host ?? "") || $0.path=="/messages" || $0.path.hasPrefix("/messages/")} ?? false
  if a.targetFrame?.isMainFrame != false, !a.shouldPerformDownload, isFacebook,
     ["https","http"].contains(u.scheme), a.request.httpMethod=="GET",
     !internalRoute, host != "accountscenter.facebook.com",
     a.navigationType == .linkActivated || a.targetFrame==nil || (fromInbox && !section.isEmpty && a.sourceFrame.isMainFrame) {
   done(.cancel)
   if fixture {
    if clicked {trace("Trusted external click");return}
    fixtureURLs.append(u.path);trace("Blocked simulated external link")
   }else if clicked {NSWorkspace.shared.open(u)}
   return
  }
  if fixture {done(u==facebook || u.absoluteString=="about:blank" ? .allow:.cancel);return}
  if w===web, a.targetFrame?.isMainFrame==true, u.host=="www.facebook.com", u.path=="/", a.navigationType != .linkActivated, home==facebook, a.request.httpMethod=="GET", w.url?.path.hasPrefix("/messages") != true{
   done(.cancel);go(facebook);return
  }
  if u.absoluteString=="about:blank" || trusted(u){
   done(a.shouldPerformDownload ? .download:.allow);return
  }
  if u.scheme=="blob" || (u.scheme=="https" && u.host?.hasSuffix(".fbcdn.net")==true){done(.download);return}
  if clicked, ["https","http","mailto"].contains(u.scheme ?? ""){NSWorkspace.shared.open(u)}
  done(.cancel)
 }
 func webView(_ w:WKWebView,createWebViewWith config:WKWebViewConfiguration,for a:WKNavigationAction,windowFeatures:WKWindowFeatures)->WKWebView?{
  guard a.targetFrame==nil,a.sourceFrame.isMainFrame,let u=a.request.url,
        trusted(u) || u.absoluteString=="about:blank" else{return nil}
  let p=make(config);popups.append(p);p.makeKeyAndOrderFront(nil);return p.contentView as? WKWebView
 }
 func webViewDidClose(_ w:WKWebView){if w !== web{w.window?.close()}}
 func webView(_ w:WKWebView,runOpenPanelWith params:WKOpenPanelParameters,initiatedByFrame frame:WKFrameInfo,completionHandler done:@escaping([URL]?)->Void){
  guard frame.isMainFrame,let page=w.url,trusted(page),let window=w.window else{done(nil);return}
  let p=NSOpenPanel();p.allowsMultipleSelection=params.allowsMultipleSelection
  p.beginSheetModal(for:window){done($0 == .OK ? p.urls:nil)}
 }
 func webView(_ w:WKWebView,requestMediaCapturePermissionFor origin:WKSecurityOrigin,initiatedByFrame frame:WKFrameInfo,type:WKMediaCaptureType,decisionHandler done:@escaping(WKPermissionDecision)->Void){
  done(frame.isMainFrame && [0,443].contains(origin.port) && origin.protocol=="https" && ["www.facebook.com","www.messenger.com"].contains(origin.host) ? .prompt:.deny)
 }
 func webView(_ w:WKWebView,decidePolicyFor response:WKNavigationResponse,decisionHandler done:@escaping(WKNavigationResponsePolicy)->Void){
  let attachment=(response.response as? HTTPURLResponse)?.value(forHTTPHeaderField:"Content-Disposition")?.lowercased().hasPrefix("attachment") ?? false
  done(response.canShowMIMEType && !attachment ? .allow:.download)
 }
 func webView(_ w:WKWebView,navigationAction:WKNavigationAction,didBecome download:WKDownload){download.delegate=self}
 func webView(_ w:WKWebView,navigationResponse:WKNavigationResponse,didBecome download:WKDownload){download.delegate=self}
 func download(_ download:WKDownload,decideDestinationUsing response:URLResponse,suggestedFilename:String,completionHandler done:@escaping(URL?)->Void){
  let p=NSSavePanel();p.nameFieldStringValue=(suggestedFilename as NSString).lastPathComponent
  show();p.beginSheetModal(for:win){done($0 == .OK ? p.url:nil)}
 }
 func download(_ download:WKDownload,didFailWithError e:Error,resumeData:Data?){message(e.localizedDescription)}
 func webViewWebContentProcessDidTerminate(_ w:WKWebView){w.reload()}
 func webView(_ w:WKWebView,didFinish navigation:WKNavigation!){if w===web{retries=0;pendingClick=nil}}
 func webView(_ w:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError e:Error){
  guard w===web,(e as NSError).code != NSURLErrorCancelled,(e as NSError).domain==NSURLErrorDomain else{return}
  retries+=1;let attempt=retries
  win.title="Marsul  ·  Connection failed — ⌘R to retry"
  DispatchQueue.main.asyncAfter(deadline:.now()+Double(min(attempt*4,60))){if self.retries==attempt && !w.isLoading{self.reloadPage()}}
 }
}
let app=NSApplication.shared
let delegate=App()
app.delegate=delegate
app.setActivationPolicy(.regular)
app.run()

