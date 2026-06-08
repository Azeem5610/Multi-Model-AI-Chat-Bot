class AIModel {
  final String id;
  final String name;
  final String provider;
  final List<String> features;
  final String endpoint;
  final String modelIdentifier; 

  const AIModel({
    required this.id,
    required this.name,
    required this.provider,
    required this.features,
    required this.endpoint,
    required this.modelIdentifier,
  });
}