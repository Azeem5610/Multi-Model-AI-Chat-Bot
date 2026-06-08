import '../constants/ai_models.dart';
import '../models/ai_model.dart';

class ModelPreferences {
  static String _selectedModelId = AIModels.availableModels.first.id;
  
  static void saveSelectedModel(String modelId) {
    _selectedModelId = modelId;
  }
  
  static String getSelectedModel() {
    return _selectedModelId;
  }
  
  static AIModel getSelectedModelData() {
    return AIModels.getModelById(_selectedModelId);
  }
}