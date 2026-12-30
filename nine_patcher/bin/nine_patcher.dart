import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:image/image.dart';
import 'package:nine_patcher/nine_patcher.dart';
import 'package:path/path.dart' as path;

// Parses the scale from a path like '/blah/Nx/image.9.png'.
// Returns null if the scale is not present.
double? scaleFromPath(String path) {
  final exp = RegExp(r'/([\d\.]+)x/[^/]*$');
  final match = exp.firstMatch(path);

  return match != null ? double.tryParse(match[1]!) : null;
}

// Turns a name like '/blah/image.9.png' into 'image.png'.
// If the name does not end in '.9.png', the basename is returned unchanged.
String baseNameWithNewExtension(String input) {
  return path
      .basename(input)
      .replaceFirstMapped(RegExp(r'\.9(\.[^\.]+)$'), (m) => m[1]!);
}

void main(List<String> arguments) async {
  final parser = ArgParser()
    ..addFlag(
      'metadata',
      defaultsTo: true,
      help: 'Write metadata to a .9.json file',
    )
    ..addFlag(
      'image',
      defaultsTo: true,
      help: 'Write the naked image to a .png file',
    )
    ..addFlag('help', negatable: false, abbr: 'h');

  final args = parser.parse(arguments);

  if (args.rest.isEmpty || (args['help'] as bool)) {
    stdout
      ..writeln(
        'Usage: nine_patcher <path to 9-patch image> [output directory]',
      )
      ..writeln(parser.usage);

    return;
  }

  final input = path.absolute(args.rest[0]);
  final output = args.rest.length == 2 ? args.rest[1] : path.dirname(input);

  if (!Directory(output).existsSync()) {
    stdout.writeln('Output directory "$output" does not exist.');
    return;
  }

  final outputImage = path.join(output, baseNameWithNewExtension(input));

  // Decode the image file at the given path
  final image = await decodeImageFile(input);
  if (image == null) {
    stdout.writeln('Unable to decode image "$input".');
    return;
  }

  // Now extract the 9-patch metadata from the image
  final np = NinePatchImage.fromImage(
    image,

    // Optional metadata
    name: path.basename(outputImage),
    scale: scaleFromPath(input),
  );

  // Now save the naked image, and metadata
  if (args['image'] as bool) {
    if (path.equals(input, outputImage)) {
      stdout.writeln('Input and output filenames are the same.');
      return;
    }

    stdout.writeln('Writing image to "$outputImage".');
    final success = await encodeImageFile(outputImage, np.image);
    if (!success) {
      // TODO(bramp): Get better errors :/
      stdout.writeln('Unable to encode image "$outputImage".');
      return;
    }
  }

  if (args['metadata'] as bool) {
    final outputJson = path.setExtension(outputImage, '.9.json');
    stdout.writeln('Writing metadata to "$outputJson".');
    final file = File(outputJson);
    await file.writeAsString(jsonEncode(np.metadata));
  }
}
