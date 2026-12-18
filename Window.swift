import AppKit
import WebKit

extension App {
 func installCompactWindow(){
  win.styleMask.insert(.fullSizeContentView)
  win.titleVisibility = .hidden
  win.titlebarAppearsTransparent=true
  win.titlebarSeparatorStyle = .none
  win.isMovableByWindowBackground=false
  web.underPageBackgroundColor = .windowBackgroundColor
  if #available(macOS 26.0,*) { web.obscuredContentInsets = NSEdgeInsets() }
 }
 @objc func searchChats(){
  show();win.makeFirstResponder(web)
  web.evaluateJavaScript("""
  (()=>{
   const choices=[...document.querySelectorAll('[role="navigation"] input, input[type="search"], input[role="combobox"], [role="combobox"][contenteditable="true"]')].filter(e=>e.getClientRects().length && e.getBoundingClientRect().width>15 && !e.closest('[role="banner"]'));
   const input=choices.find(e=>e.closest('[role="navigation"]'))||choices[0];
   if(!input)return false;
   input.focus();input.click();
   return document.activeElement===input;
  })()
  """,in:nil,in:WKContentWorld.world(name:"Marsul")){result in
   if case .success(let value)=result, value as? Bool==true{return}
   NSSound.beep()
  }
 }
}
