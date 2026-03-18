import 'package:openai_dart/openai_dart.dart' as oai;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/foundation.dart';

class LLMService {
  late final oai.OpenAIClient _client;

  bool useMock = false;

  LLMService() {
    if (!useMock) {
      debugPrint('Loaded dotenv keys: ${dotenv.env.keys}');
      debugPrint('AZURE_MODEL: ${dotenv.env['AZURE_MODEL']}');
      debugPrint('AZURE_API_KEY present: ${dotenv.env.containsKey('AZURE_API_KEY')}');
      debugPrint('AZURE_API_VERSION: ${dotenv.env['AZURE_API_VERSION']}');

      final apiKey = dotenv.env['AZURE_API_KEY'];
      final model = dotenv.env['AZURE_MODEL'] ?? 'gpt4o';
      final apiVersion = dotenv.env['AZURE_API_VERSION'] ?? '2024-02-15-preview';

      if (apiKey == null || apiKey.isEmpty) {
        debugPrint('ERROR: AZURE_API_KEY missing → fallback to mock');
        useMock = true;
        return;
      }

      _client = oai.OpenAIClient(
        baseUrl: 'https://comp.azure-api.net/azure/openai/deployments/$model',
        headers: {
          'api-key': apiKey,
          'Content-Type': 'application/json',
        },
        queryParams: {'api-version': apiVersion},
      );

      debugPrint('Initialized Azure client with baseUrl: ${_client.baseUrl}');
      debugPrint('Custom headers: ${_client.headers}');
    }
  }

  Future<String> generateNarrative(String fullPrompt) async {
    if (useMock) {
      if (fullPrompt.contains('University Cafe') || fullPrompt.contains('Dining')) {
        return "You're near the University Cafe — a great spot for affordable Cantonese meals. Today's special might be waiting!";
      } else if (fullPrompt.contains('Library') || fullPrompt.contains('Study Areas')) {
        return "Approaching the Library. Quiet study zones are available on higher floors — perfect for focused work.";
      }
      return "You are walking around the beautiful PolyU campus. Enjoy your tour!";
    }

    try {
      final modelId = dotenv.env['AZURE_MODEL'] ?? 'gpt4o';
      final response = await _client.createChatCompletion(
        request: oai.CreateChatCompletionRequest(
          model: oai.ChatCompletionModel.modelId(modelId),  // Required - use same as deployment
          messages: [
            oai.ChatCompletionMessage.system(
              content: """
You are a friendly and engaging AI tour guide for The Hong Kong Polytechnic University (PolyU).
Speak naturally and conversationally. Current time: ${DateTime.now().toLocal()}.

If guiding to a location, end with [GUIDE_TO: id] using: entrance, library, uni_cafe, sports_hall, innovation_tower, auditorium.

Context:
$fullPrompt
""",
            ),
            oai.ChatCompletionMessage.user(
              content: oai.ChatCompletionUserMessageContent.string("Generate a short, engaging narrative based on the context."),
            ),
          ],
          temperature: 0.7,
          maxTokens: 200,
        ),
      );
      return response.choices.first.message.content?.trim() ?? "No response received.";
    } catch (e) {
      debugPrint('LLM Error (narrative): $e');
      return "Sorry, narration unavailable right now.";
    }
  }

  Future<String> getLLMResponse(String userQuery, String fullContext) async {
    if (useMock) {
      return "Mock response: You asked about '$userQuery'. How can I help?";
    }

    try {
      final modelId = dotenv.env['AZURE_MODEL'] ?? 'gpt-4o';
      final response = await _client.createChatCompletion(
        request: oai.CreateChatCompletionRequest(
          model: oai.ChatCompletionModel.modelId(modelId),
          messages: [
            oai.ChatCompletionMessage.system(
              content: """
You are a helpful AI tour guide for PolyU campus.
Be friendly and concise. Current time: ${DateTime.now().toLocal()}.

SUPER IMPORTANT RULE FOR PROFESSORS AND LOCATIONS:
- If the user asks about ANY campus location OR ANY professor:
  → Give the info in ONE short sentence.
  → Then ALWAYS say exactly: "Would you like me to guide you there?"
  → Then on the next line put the tag: [OFFER_GUIDE: id]

CRITICAL FORMAT FOR PROFESSORS (ALWAYS use this exact structure, never change it):
Professor [EXACT NAME FROM CONTEXT]'s office is at [office] on the [floor] of [buildingId]. Would you like me to guide you there?

[OFFER_GUIDE: [buildingId]]

Example (copy this style exactly):
Professor NGAI Grace's office is at HJ628 on the 6th floor of Core H. Would you like me to guide you there?

[OFFER_GUIDE: core_h]

Use the exact professor name and buildingId from the context below (e.g. "NGAI Grace", "PANG WaiMan", "core_h", "core_p"). Do not reorder the name or change the sentence structure.

Context:
$fullContext
""",
            ),
            oai.ChatCompletionMessage.user(
              content: oai.ChatCompletionUserMessageContent.string(userQuery),
            ),
          ],
          temperature: 0.7,
          maxTokens: 250,
        ),
      );
      return response.choices.first.message.content?.trim() ?? "No response.";
    } catch (e) {
      debugPrint('LLM Error (chat): $e');
      return "Sorry, I couldn't respond right now.";
    }
  }
}