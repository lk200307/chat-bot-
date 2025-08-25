import 'dart:convert';
import 'package:http/http.dart' as http;

class OpenAIService {
  final String apiKey =
      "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"; // ⚠️ keep this secret, don’t hardcode in production

  Future<String> sendMessage(String message) async {
    final url = Uri.parse("https://api.openai.com/v1/chat/completions");

    final response = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $apiKey",
      },
      body: jsonEncode({
        "model": "gpt-4o-mini",
        "messages": [
          {"role": "system", "content": "You are a helpful assistant."},
          {"role": "user", "content": message},
        ],
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data["choices"][0]["message"]["content"];
    } else {
      throw Exception("Failed to fetch response: ${response.body}");
    }
  }
}
