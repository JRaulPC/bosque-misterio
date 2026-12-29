// Impide que las ventanas de prueba de Godot se vean, pasen al frente o quiten el teclado (macOS).
// Son transparentes en vez de estar ocultas, para que Godot siga dibujando y las fotos salgan igual.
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
	// Godot vuelve a activar el ratón en su ventana mientras corre: sin esto, no se ve pero se queda con los clics.
	SEL raton = @selector(setIgnoresMouseEvents:);
	void (*ignorar)(id, SEL, BOOL) = (void *)method_getImplementation(class_getInstanceMethod(NSWindow.class, raton));
	cambiar(NSWindow.class, raton, ^(NSWindow *yo, BOOL b) { ignorar(yo, raton, YES); });
	void (^esconder)(NSWindow *, id) = ^(NSWindow *yo, id quien) {
		yo.alphaValue = 0;
		yo.ignoresMouseEvents = YES;
		yo.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorIgnoresCycle;
		[yo orderBack:quien];
	};
	cambiar(NSWindow.class, @selector(makeKeyAndOrderFront:), esconder);
	cambiar(NSWindow.class, @selector(orderFront:), esconder);
	// Tapada o en otro escritorio, Godot dejaría de dibujar y la prueba no acabaría nunca.
	cambiar(NSWindow.class, @selector(occlusionState), ^NSWindowOcclusionState(NSWindow *yo) { return NSWindowOcclusionStateVisible; });
	cambiar(NSWindow.class, @selector(orderFrontRegardless), ^(NSWindow *yo) { esconder(yo, nil); });
}
