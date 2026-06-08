import 'dart:convert';
import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

import '../constants/ai_models.dart';
import '../models/ai_model.dart';
import 'model_preferences.dart';
import 'env_config.dart';

class TtsService {
  final FlutterTts _flutterTts = FlutterTts();

  Future<void> init() async {
    await _flutterTts.setLanguage("en-US"); // Default language
    await _flutterTts.setSpeechRate(0.5); // Speed (0.0 to 1.0)
    await _flutterTts.setVolume(1.0); // Volume (0.0 to 1.0)
    await _flutterTts.setPitch(1.0); // Pitch (0.5 to 2.0)
  }

  Future<void> setLanguage(String languageCode) async {
    await _flutterTts.setLanguage(languageCode);
  }

  Future<void> speak(String text) async {
    await _flutterTts.speak(text);
  }

  Future<void> stop() async {
    await _flutterTts.stop();
  }

  void dispose() {
    _flutterTts.stop();
  }
}

class SpeechToTextService {
  static const String _defaultBaseUrl = 'https://api-inference.huggingface.co/models/openai/whisper-large-v3';

  String get _baseUrl => EnvConfig.get(
        'HUGGING_FACE_STT_MODEL_URL',
        defaultValue: _defaultBaseUrl,
      );

  String get _apiKey => EnvConfig.require('HUGGING_FACE_API_KEY');
  
  Future<String> transcribeAudio(File audioFile) async {
    try {
      final bytes = await audioFile.readAsBytes();
      
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'audio/wav', // or audio/flac, audio/mp3 depending on your file
        },
        body: bytes,
      );
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['text'] ?? 'No transcription available';
      } else if (response.statusCode == 503) {
        // Model is loading, retry after a few seconds
        await Future.delayed(Duration(seconds: 5));
        return transcribeAudio(audioFile);
      } else {
        throw Exception('Failed to transcribe: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      throw Exception('Error transcribing audio: $e');
    }
  }
}




// class FlootifyApiService {
//   static const String _baseUrl = "https://router.huggingface.co/v1";
//   static const String _model = "moonshotai/Kimi-K2-Instruct:groq";

 

//   Future<String> getResponse(String userMessage) async {
//     try {
//       final response = await http.post(
//         Uri.parse("$_baseUrl/chat/completions"),
//         headers: {
//           "Authorization": "Bearer $_apiKey",
//           "Content-Type": "application/json",
//         },
//         body: jsonEncode({
//           "model": _model,
//           "messages": [{"role": "user", "content": userMessage}],
//         }),
//       );

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         return data['choices'][0]['message']['content'];
//       } else {
//         throw Exception("API Error: ${response.statusCode}");
//       }
//     } catch (e) {
//       throw Exception("Failed to call API: $e");
//     }
//   }
// }


// class EnhancedFlootifyApiService {
//   AIModel get _currentModel => ModelPreferences.getSelectedModelData();
  
//   void switchModel(String modelId) {
//     ModelPreferences.saveSelectedModel(modelId);
//   }
  
//   Future<String> getResponse(String prompt) async {
//     try {
//       final response = await http.post(
//         Uri.parse("${AIModels.baseUrl}/chat/completions"),
//         headers: {
//           "Authorization": "Bearer ${AIModels.apiKey}",
//           "Content-Type": "application/json",
//         },
//         body: jsonEncode({
//           "model": _currentModel.modelIdentifier,
//           "messages": [
//             {
//               "role": "user", 
//               "content": prompt
//             }
//           ],
//         }),
//       );

//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         return data['choices'][0]['message']['content'];
//       } else {
//         throw Exception('API Error: ${response.statusCode} - ${response.body}');
//       }
//     } catch (e) {
//       throw Exception('Error calling ${_currentModel.provider} via Hugging Face: $e');
//     }
//   }
  
//   AIModel get currentModel => _currentModel;
// }


class EnhancedFlootifyApiService {
  AIModel get _currentModel => ModelPreferences.getSelectedModelData();
  
  void switchModel(String modelId) {
    ModelPreferences.saveSelectedModel(modelId);
  }
  
  Future<String> getResponse(String prompt) async {
    try {
      final response = await http.post(
         Uri.parse("${AIModels.baseUrl}/chat/completions"),
          headers: {
          "Authorization": "Bearer ${AIModels.apiKey}",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "model": _currentModel.modelIdentifier,
          "messages": [
            {
              "role": "user", 
              "content": prompt
            }
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'];
      } else {
         throw Exception('API Error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      throw Exception('Error calling ${_currentModel.provider} via Hugging Face: $e');
    }
  }
  
  AIModel get currentModel => _currentModel;
}

