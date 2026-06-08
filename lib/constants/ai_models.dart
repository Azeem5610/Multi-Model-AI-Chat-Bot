import '../models/ai_model.dart';
import '../services/env_config.dart';

// class AIModels {
//   static const String _baseUrl = "https://router.huggingface.co/v1";

//   static const List<AIModel> availableModels = [
//     AIModel(
//       id: 'kimi-novita',
//       name: 'Kimi K2 Instruct',
//       provider: 'Novita',
//       description: 'High-performance AI model optimized for instruction following and creative tasks.',
//       iconPath: 'assets/icons/novita.png',
//       features: ['Fast Response', 'Creative Writing', 'Code Generation'],
//       modelIdentifier: 'moonshotai/Kimi-K2-Instruct:novita',
//     ),
//     AIModel(
//       id: 'kimi-fireworks',
//       name: 'Kimi K2 Instruct',
//       provider: 'Fireworks AI',
//       description: 'Lightning-fast AI model with excellent reasoning capabilities and low latency.',
//       iconPath: 'assets/icons/fireworks.png',
//       features: ['Ultra Fast', 'Reasoning', 'Low Latency'],
//       modelIdentifier: 'moonshotai/Kimi-K2-Instruct:fireworks-ai',
//     ),
//     AIModel(
//       id: 'kimi-groq',
//       name: 'Kimi K2 Instruct',
//       provider: 'Groq',
//       description: 'Blazing fast inference with exceptional performance for real-time applications.',
//       iconPath: 'assets/icons/groq.png',
//       features: ['Blazing Fast', 'Real-time', 'High Throughput'],
//       modelIdentifier: 'moonshotai/Kimi-K2-Instruct:groq',
//     ),
//     AIModel(
//       id: 'kimi-featherless',
//       name: 'Kimi K2 Instruct',
//       provider: 'Featherless AI',
//       description: 'Lightweight and efficient AI model perfect for mobile and edge computing.',
//       iconPath: 'assets/icons/featherless.png',
//       features: ['Lightweight', 'Efficient', 'Mobile Optimized'],
//       modelIdentifier: 'moonshotai/Kimi-K2-Instruct:featherless-ai',
//     ),
//   ];

//   static AIModel getModelById(String id) {
//     return availableModels.firstWhere(
//       (model) => model.id == id,
//       orElse: () => availableModels.first,
//     );
//   }

//   // Getter methods for API configuration
//   static String get baseUrl => _baseUrl;
//   static String get apiKey => _apiKey;
// }

// // services/model_preferences.dart
// class ModelPreferences {
//   static String _selectedModelId = AIModels.availableModels.first.id;
  
//   static void saveSelectedModel(String modelId) {
//     _selectedModelId = modelId;
//   }
  
//   static String getSelectedModel() {
//     return _selectedModelId;
//   }
  
//   static AIModel getSelectedModelData() {
//     return AIModels.getModelById(_selectedModelId);
//   }
// }


class AIModels {
  static const String _baseUrl = "https://router.huggingface.co/v1";
  static const List<AIModel> availableModels = [
    AIModel(
      id: 'kimi-novita',
      name: 'Kimi K2 Instruct',
      provider: 'Novita',
     // description: 'High-performance AI model optimized for instruction following and creative tasks.',
      //iconPath: 'assets/icons/novita.png', // You'll need to add these icons
      features: ['Fast Response', 'Creative Writing', 'Code Generation'],
      endpoint: 'https://api.novita.ai/v3/openai/chat/completions',
      modelIdentifier: 'moonshotai/Kimi-K2-Instruct:novita',
  
    ),
    AIModel(
      id: 'kimi-fireworks',
      name: 'Kimi K2 Instruct',
      provider: 'Fireworks AI',
      //description: 'Lightning-fast AI model with excellent reasoning capabilities and low latency.',
     // iconPath: 'assets/icons/fireworks.png',
      features: ['Ultra Fast', 'Reasoning', 'Low Latency'],
      modelIdentifier: 'moonshotai/Kimi-K2-Instruct:fireworks-ai',
      endpoint: 'https://api.fireworks.ai/inference/v1/chat/completions',

    ),
    AIModel(
      id: 'kimi-groq',
      name: 'Kimi K2 Instruct',
      provider: 'Groq',
     // description: 'Blazing fast inference with exceptional performance for real-time applications.',
    //  iconPath: 'assets/icons/groq.png',
      features: ['Blazing Fast', 'Real-time', 'High Throughput'],
      endpoint: 'https://api.groq.com/openai/v1/chat/completions',
      modelIdentifier: 'moonshotai/Kimi-K2-Instruct:groq',
    ),
    AIModel(
      id: 'kimi-featherless',
      name: 'Kimi K2 Instruct',
      provider: 'Featherless AI',
     // description: 'Lightweight and efficient AI model perfect for mobile and edge computing.',
     // iconPath: 'assets/icons/featherless.png',
      features: ['Lightweight', 'Efficient', 'Mobile Optimized'],
      endpoint: 'https://api.featherless.ai/v1/chat/completions',
      modelIdentifier: 'moonshotai/Kimi-K2-Instruct:featherless-ai',
 
    ),
  ];

  static AIModel getModelById(String id) {
    return availableModels.firstWhere(
      (model) => model.id == id,
      orElse: () => availableModels.first,
    );
  }

    // Getter methods for API configuration
  static String get baseUrl =>
      EnvConfig.get('HUGGING_FACE_ROUTER_BASE_URL', defaultValue: _baseUrl);
  static String get apiKey => EnvConfig.require('HUGGING_FACE_API_KEY');


}

