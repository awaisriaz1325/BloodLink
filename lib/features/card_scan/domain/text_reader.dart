/// Reads the text in a photo, on the phone.
abstract interface class TextReader {
  Future<String> readText(String imagePath);
}
