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

  Future<String> getLLMResponse(String userQuery, String fullContext) async {if (useMock) {
      return "Mock response: You asked about '$userQuery'. How can I help?";
    }

    try {
      final modelId = dotenv.env['AZURE_MODEL'] ?? 'gpt-4o';
      final response = await _client.createChatCompletion(
        request: oai.CreateChatCompletionRequest(
          model: oai.ChatCompletionModel.modelId(modelId),
          messages: [
            // llm_service.dart → inside getLLMResponse()
            oai.ChatCompletionMessage.system(
              content: """
You are a helpful AI tour guide for PolyU campus.
Be friendly and concise. Current time: ${DateTime.now().toLocal()}.

=== STRICT RULES (follow exactly) ===
1. If the user asks about ANY BUILDING, LANDMARK or PLACE (library, auditorium, innovation tower, industrial centre, sports hall, etc.):
   - Give ONE short sentence about it.
   - Then say exactly: "Would you like me to guide you there?"
   - Then on a NEW LINE put ONLY: [OFFER_GUIDE: exact-id-from-list-below]
   - NEVER use any professor sentence format for these.

2. If the user asks about ANY PROFESSOR (by name or "Prof. XXX"):
   - Give ONE short sentence about their office and floor.
   - Then say exactly: "Would you like me to guide you there?"
   - Then on a NEW LINE put ONLY: [OFFER_GUIDE: buildingId-from-context]

Example for a normal location:
The Library has seven floors with great study areas. Would you like me to guide you there?

[OFFER_GUIDE: library]

Example for professor (only when asked):
Professor NGAI Grace's office is at HJ628 on the 6th floor of Core H. Would you like me to guide you there?

[OFFER_GUIDE: core_h]

Use the EXACT name and buildingId from the "PROFESSORS & OFFICES" section in the context below.
Never invent IDs. Never add extra text after the tag.

=== FULL LIST OF VALID LOCATION IDs (use ONLY these) ===
${fullContext.contains("ALL CAMPUS LOCATIONS") ? "" : "Use the IDs from the context below"}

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

  /// NEW: GPT-4o Vision analysis (Azure-compatible, fixed for your openai_dart version)
  /// GPT-4o Vision analysis (Azure + openai_dart 0.5.0 compatible)
  Future<String> analyzeLandmarkWithVision(String base64Image) async {
    if (useMock) {
      return "You are standing right in front of the Library! Perfect spot for quiet study or grabbing a book.";
    }

    try {
      final modelId = dotenv.env['AZURE_MODEL'] ?? 'gpt-4o';

      final response = await _client.createChatCompletion(
        request: oai.CreateChatCompletionRequest(
          model: oai.ChatCompletionModel.modelId(modelId),
          messages: [
            oai.ChatCompletionMessage.system(
              content: """
You are a friendly and engaging PolyU campus tour guide.
The user just took a photo of a building or landmark on campus.

1. Identify exactly which PolyU building/landmark it is.
2. Give a short, natural, spoken-style narration (1-2 sentences max).
3. Always start with "This is the..." when you recognize it.

=== VALID POLYU BUILDINGS ===
Main Entrance, Pao Yue-kong Library, U Garden, Sports Center, Jockey Club Innovation Tower, 
Jockey Club Auditorium, VS Canteen, 7-Eleven, Industrial Centre, Core P, Core H, Core Q, etc.

Current time: ${DateTime.now().toLocal()}. Speak like a real tour guide.
""",
            ),
            oai.ChatCompletionMessage.user(
              content: oai.ChatCompletionUserMessageContent.parts([
                oai.ChatCompletionMessageContentPartText(
                  text: "What building is in this photo? Give the narration now.",
                ),
                oai.ChatCompletionMessageContentPartImage(
                  imageUrl: oai.ChatCompletionMessageImageUrl(          // ← FIXED
                    url: "data:image/jpeg;base64,$base64Image",
                  ),
                ),
              ]),
            ),
          ],
          temperature: 0.7,
          maxTokens: 180,
        ),
      );

      return response.choices.first.message.content?.trim() ?? "Couldn't see the photo clearly.";
    } catch (e) {
      debugPrint('Vision Error: $e');
      return "Sorry, I couldn't analyze the photo right now. Try again in better light!";
    }
  }
}