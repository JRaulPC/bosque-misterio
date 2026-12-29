// Quita el fondo de una imagen con lo que trae el Mac (Vision, macOS 14 o posterior): no sale nada del ordenador.
//   sinfondo entrada salida.png     escribe la figura con el fondo transparente, recortada a ella. Sale con 3 si no distingue ninguna
// Lo compila y lo llama sinfondo.mjs.
#import <CoreImage/CoreImage.h>
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <Vision/Vision.h>

static int fallo(NSString *t, int codigo) { fprintf(stderr, "%s\n", t.UTF8String); return codigo; }

/// Lo que ocupa la figura. Una fila o columna cuenta si tiene al menos un 1 % opaco: así no estira el recorte una mota suelta.
static CGRect ocupa(CGImageRef i) {
	size_t w = CGImageGetWidth(i), h = CGImageGetHeight(i);
	NSMutableData *d = [NSMutableData dataWithLength:w * h];
	CGContextRef c = CGBitmapContextCreate(d.mutableBytes, w, h, 8, w, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
	CGContextDrawImage(c, CGRectMake(0, 0, w, h), i);
	CGContextRelease(c);
	const uint8_t *a = d.bytes;
	NSMutableIndexSet *xs = [NSMutableIndexSet new], *ys = [NSMutableIndexSet new];
	for (size_t y = 0; y < h; y++) { size_t s = 0; for (size_t x = 0; x < w; x++) s += a[y * w + x] > 127; if (s > w / 100) [ys addIndex:y]; }
	for (size_t x = 0; x < w; x++) { size_t s = 0; for (size_t y = 0; y < h; y++) s += a[y * w + x] > 127; if (s > h / 100) [xs addIndex:x]; }
	if (!xs.count || !ys.count) return CGRectNull;
	return CGRectMake(xs.firstIndex, ys.firstIndex, xs.lastIndex - xs.firstIndex + 1, ys.lastIndex - ys.firstIndex + 1);
}

int main(int n, char **v) { @autoreleasepool {
	if (n != 3) return fallo(@"Faltan la entrada y la salida.", 2);
	if (@available(macOS 14.0, *)) {} else return fallo(@"Hace falta macOS 14 o posterior.", 2);
	CIImage *foto = [CIImage imageWithContentsOfURL:[NSURL fileURLWithPath:@(v[1])] options:@{kCIImageApplyOrientationProperty: @YES}];
	if (!foto) return fallo(@"No se puede leer la imagen.", 2);
	CGRect todo = foto.extent;
	NSError *e = nil;
	// Una imagen de trama confunde a Vision: si no ve nada, se le enseña suavizada y se usa ese recorte.
	for (NSNumber *borroso in @[@0, @0.004, @0.01]) {
		CIImage *mira = foto;
		if (borroso.doubleValue > 0) mira = [[foto.imageByClampingToExtent imageByApplyingGaussianBlurWithSigma:borroso.doubleValue * MAX(todo.size.width, todo.size.height)] imageByCroppingToRect:todo];
		VNImageRequestHandler *h = [[VNImageRequestHandler alloc] initWithCIImage:mira options:@{}];
		VNGenerateForegroundInstanceMaskRequest *p = [VNGenerateForegroundInstanceMaskRequest new];
		if (![h performRequests:@[p] error:&e]) return fallo(e.localizedDescription, 2);
		VNInstanceMaskObservation *o = p.results.firstObject;
		if (!o.allInstances.count) continue;
		CVPixelBufferRef m = [o generateScaledMaskForImageForInstances:o.allInstances fromRequestHandler:h error:&e];
		if (!m) return fallo(e.localizedDescription, 2);
		CIImage *mascara = [CIImage imageWithCVPixelBuffer:m];
		mascara = [mascara imageByApplyingTransform:CGAffineTransformMakeScale(todo.size.width / mascara.extent.size.width, todo.size.height / mascara.extent.size.height)];
		mascara = [mascara imageByApplyingTransform:CGAffineTransformMakeTranslation(todo.origin.x, todo.origin.y)];
		CIImage *sale = [foto imageByApplyingFilter:@"CIBlendWithRedMask" withInputParameters:@{kCIInputMaskImageKey: mascara, kCIInputBackgroundImageKey: [CIImage.emptyImage imageByCroppingToRect:todo]}];
		CGColorSpaceRef color = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
		CGImageRef entera = [[CIContext context] createCGImage:sale fromRect:todo format:kCIFormatRGBA8 colorSpace:color];
		CGColorSpaceRelease(color); CVPixelBufferRelease(m);
		if (!entera) return fallo(@"No se puede dibujar el resultado.", 2);
		CGRect r = ocupa(entera);
		if (CGRectIsNull(r)) { CGImageRelease(entera); continue; }
		CGImageRef figura = CGImageCreateWithImageInRect(entera, r);
		CGImageDestinationRef d = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:@(v[2])], CFSTR("public.png"), 1, NULL);
		if (!d) return fallo(@"No se puede escribir el resultado.", 2);
		CGImageDestinationAddImage(d, figura, NULL);
		BOOL bien = CGImageDestinationFinalize(d);
		CFRelease(d); CGImageRelease(figura); CGImageRelease(entera);
		return bien ? 0 : fallo(@"No se puede escribir el resultado.", 2);
	}
	return fallo(@"No distingo ninguna figura en la imagen.", 3);
} }
