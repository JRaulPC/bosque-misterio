// Impide que las ventanas de prueba de Godot pasen al frente y quiten el teclado (macOS).
// Se carga con DYLD_INSERT_LIBRARIES solo en las pruebas; no cambia Godot ni el editor.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static void cambiar(Class c, SEL s, id bloque) {
	Method m = class_getInstanceMethod(c, s);
	if (m) class_replaceMethod(c, s, imp_implementationWithBlock(bloque), method_getTypeEncoding(m));
}

__attribute__((constructor)) static void empezar(void) {
	Class app = NSApplication.class;
	SEL politica = @selector(setActivationPolicy:);
	BOOL (*original)(id, SEL, NSInteger) = (void *)method_getImplementation(class_getInstanceMethod(app, politica));
	cambiar(app, politica, ^BOOL(id yo, NSInteger p) { return original(yo, politica, NSApplicationActivationPolicyProhibited); });
	cambiar(app, @selector(activateIgnoringOtherApps:), ^(id yo, BOOL b) {});
	cambiar(app, @selector(activate), ^(id yo) {});
	cambiar(NSRunningApplication.class, @selector(activateWithOptions:), ^BOOL(id yo, NSUInteger o) { return NO; });
	cambiar(NSWindow.class, @selector(makeKeyAndOrderFront:), ^(NSWindow *yo, id quien) { [yo orderBack:quien]; });
	cambiar(NSWindow.class, @selector(orderFront:), ^(NSWindow *yo, id quien) { [yo orderBack:quien]; });
}
