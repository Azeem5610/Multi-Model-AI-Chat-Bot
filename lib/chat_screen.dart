import 'dart:ui';
import 'package:flootify_ai/model_selection_screen.dart';
import 'package:flootify_ai/services/model_preferences.dart';
import 'package:flootify_ai/services/services.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'dart:io';
import 'models/ai_model.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  
  // Store chat history per model - THIS IS THE KEY CHANGE
  final Map<String, List<ChatMessage>> _modelChats = {};
  final Map<String, String> _modelContexts = {};
  
  List<ChatMessage> _messages = [];
  bool _isLoading = false;
  String _conversationContext = "";
  AIModel? _currentModel;
  
  // Voice services
  late TtsService _ttsService;
  late SpeechToTextService _speechToTextService;
  
  // API service
  late EnhancedFlootifyApiService _apiService;
  
  // Recording
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  bool _isTranscribing = false;
  bool _isSpeaking = false;
  String? _currentSpeakingMessage;
  String? _recordingPath;

  // Animation controllers
  late AnimationController _pulseController;
  late AnimationController _fadeController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initializeServices();
    _initializeAnimations();
    _loadCurrentModel();
  }

  void _initializeAnimations() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    _pulseController.repeat(reverse: true);
    _fadeController.forward();
  }

  Future<void> _initializeServices() async {
    _ttsService = TtsService();
    await _ttsService.init();
    
    _speechToTextService = SpeechToTextService();
    _apiService = EnhancedFlootifyApiService();
    
    await _requestMicrophonePermission();
  }

  void _loadCurrentModel() {
    final model = ModelPreferences.getSelectedModelData();
    
    // Save current chat for previous model if exists
    if (_currentModel != null) {
      final previousModelKey = _getModelKey(_currentModel!);
      _modelChats[previousModelKey] = List.from(_messages);
      _modelContexts[previousModelKey] = _conversationContext;
    }
    
    setState(() {
      _currentModel = model;
      
      if (model != null) {
        final currentModelKey = _getModelKey(model);
        
        // Load chat history for the new model
        _messages = _modelChats[currentModelKey] ?? [];
        _conversationContext = _modelContexts[currentModelKey] ?? "";
      } else {
        _messages = [];
        _conversationContext = "";
      }
    });
  }

  // Helper method to create unique key for each model
  String _getModelKey(AIModel model) {
    return '${model.provider}_${model.name}';
  }

  Future<void> _openModelSelection() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ModelSelectionScreen(),
      ),
    );

    _loadCurrentModel();
  }
  Future<void> _requestMicrophonePermission() async {
    await Permission.microphone.request();
  }

  Future<void> _startRecording() async {
    try {
      if (await _recorder.hasPermission()) {
        final path = '${Directory.systemTemp.path}/recording_${DateTime.now().millisecondsSinceEpoch}.wav';
        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.wav,
            sampleRate: 16000,
          ),
          path: path,
        );
        setState(() {
          _isRecording = true;
          _recordingPath = path;
        });
      } else {
        _showErrorSnackBar('Microphone permission denied');
      }
    } catch (e) {
      _showErrorSnackBar('Error starting recording: $e');
    }
  }

  Future<void> _stopRecording() async {
    try {
      await _recorder.stop();
      setState(() {
        _isRecording = false;
      });
      
      if (_recordingPath != null) {
        await _transcribeAudio();
      }
    } catch (e) {
      _showErrorSnackBar('Error stopping recording: $e');
    }
  }

  Future<void> _transcribeAudio() async {
    if (_recordingPath == null) return;
    
    setState(() {
      _isTranscribing = true;
    });

    try {
      final file = File(_recordingPath!);
      final transcription = await _speechToTextService.transcribeAudio(file);
      setState(() {
        _controller.text = transcription;
      });
      
      await file.delete();
    } catch (e) {
      _showErrorSnackBar('Failed to transcribe audio: $e');
    } finally {
      setState(() {
        _isTranscribing = false;
      });
    }
  }

  Future<void> _speakText(String text, String messageId) async {
  // If currently speaking the same message, stop it
  if (_isSpeaking && _currentSpeakingMessage == messageId) {
    await _stopSpeaking();
    return;
  }
  
  // If speaking a different message, stop it first
  if (_isSpeaking && _currentSpeakingMessage != messageId) {
    await _stopSpeaking();
  }
  
  setState(() {
    _isSpeaking = true;
    _currentSpeakingMessage = messageId;
  });
  
  try {
    await _ttsService.speak(text);
    
    // Only reset state if we're still speaking this message
    // (user might have clicked stop while speaking)
    if (_currentSpeakingMessage == messageId) {
      setState(() {
        _isSpeaking = false;
        _currentSpeakingMessage = null;
      });
    }
  } catch (e) {
    _showErrorSnackBar('Failed to speak: $e');
    // Reset state on error
    setState(() {
      _isSpeaking = false;
      _currentSpeakingMessage = null;
    });
  }
}

Future<void> _stopSpeaking() async {
  await _ttsService.stop();
  setState(() {
    _isSpeaking = false;
    _currentSpeakingMessage = null;
  });
}

  void _callFlootify() async {
    if (_controller.text.isEmpty) return;

    final userMessage = _controller.text;
    _controller.clear();

    setState(() {
      _messages.add(ChatMessage(
        text: userMessage,
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _isLoading = true;
    });

    try {
      _conversationContext = _messages
          .map((msg) => "${msg.isUser ? 'User' : 'AI'}: ${msg.text}")
          .join('\n');

      final answer = await _apiService.getResponse(
          _conversationContext + "\nUser: $userMessage");

      setState(() {
        _messages.add(ChatMessage(
          text: answer,
          isUser: false,
          timestamp: DateTime.now(),
        ));
      });
      
    } catch (e) {
      final errorMessage = "Error: $e";
      setState(() {
        _messages.add(ChatMessage(
          text: errorMessage,
          isUser: false,
          timestamp: DateTime.now(),
        ));
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFFFF5757),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _fadeController.dispose();
    _ttsService.dispose();
    _recorder.dispose();
    super.dispose();
  }



@override
Widget build(BuildContext context) {
  return Scaffold(
    backgroundColor: Colors.transparent,
    extendBodyBehindAppBar: true,
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF667eea),
            Color(0xFF764ba2),
            Color(0xFFf093fb),
            Color(0xFFf5576c),
          ],
          stops: [0.0, 0.3, 0.7, 1.0],
        ),
      ),
      child: Column(
        children: [
          // Glass AppBar
          SafeArea(
            child: _buildGlassModelInfo(),
          ),

           if (_isRecording || _isTranscribing || _isSpeaking)
             _buildGlassStatusBar(),
          
          // Enhanced Chat Messages
          Expanded(
            child: _messages.isEmpty
                ? _buildGlassEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                      final messageId = '${message.timestamp.millisecondsSinceEpoch}-${message.isUser}';
                      return _GlassChatBubble(
                        message: message.text,
                        isUser: message.isUser,
                        timestamp: message.timestamp,
                        showAudioButton: !message.isUser,
                        isSpeaking: _isSpeaking && _currentSpeakingMessage == messageId,
                        onAudioPressed: () => _speakText(message.text, messageId),
                        currentModel: _currentModel,
                      );
                    },
                  ),
          ),
          
          // Glass Input Area
          _buildGlassInputArea(),
        ],
      ),
    ),
  );
}

Widget _buildGlassModelInfo() {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(0.2),
                Colors.white.withOpacity(0.1),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _getProviderColors(_currentModel!.provider),
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: _getProviderColors(_currentModel!.provider)[0].withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  _getProviderIcon(_currentModel!.provider),
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Model: ${_currentModel!.provider}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black26,
                            offset: Offset(0, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _currentModel!.features.join(' • '),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _openModelSelection,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Change',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _buildGlassStatusBar() {
  return AnimatedBuilder(
    animation: _fadeAnimation,
    builder: (context, child) {
      return Opacity(
        opacity: _fadeAnimation.value,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isRecording 
                      ? [const Color(0xFFFF6B6B).withOpacity(0.3), const Color(0xFFFF8E8E).withOpacity(0.2)]
                      : _isTranscribing 
                        ? [const Color(0xFF4ECDC4).withOpacity(0.3), const Color(0xFF44B3A8).withOpacity(0.2)]
                        : [const Color(0xFF95E1D3).withOpacity(0.3), const Color(0xFF88D8C0).withOpacity(0.2)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    if (_isRecording) ...[
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _pulseAnimation.value,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF6B6B),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0xFFFF6B6B),
                                    blurRadius: 8,
                                    offset: Offset(0, 0),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        "Recording... Tap to stop",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              offset: Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ] else if (_isTranscribing) ...[
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        "Processing your voice...",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              offset: Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ] else if (_isSpeaking) ...[
                      const Icon(Icons.volume_up_rounded, color: Colors.white, size: 22),
                      const SizedBox(width: 12),
                      const Text(
                        "Speaking...",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              offset: Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Widget _buildGlassEmptyState() {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _currentModel != null 
                ? _getProviderColors(_currentModel!.provider)
                : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.1)],
            ),
            borderRadius: BorderRadius.circular(60),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Icon(
            _currentModel != null 
              ? _getProviderIcon(_currentModel!.provider)
              : Icons.chat_bubble_outline_rounded,
            size: 50,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          _currentModel != null 
            ? "Start chatting with ${_currentModel!.provider}"
            : "Start a conversation",
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            shadows: [
              Shadow(
                color: Colors.black26,
                offset: Offset(0, 2),
                blurRadius: 4,
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
        
      
      ],
    ),
  );
}

Widget _buildGlassInputArea() {
  return ClipRRect(
    borderRadius: BorderRadius.circular(25),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Container(
          padding: const EdgeInsets.only(bottom:16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white.withOpacity(0.25),
                Colors.white.withOpacity(0.1),
              ],
            ),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
            ),
          ),
          child: SafeArea(
            child: Row(
              children: [
                // Enhanced Voice Input Button with Glass Effect
                Padding(
                  padding: const EdgeInsets.only(left:5.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: _isRecording
                          ? const LinearGradient(colors: [Color(0xFFFF6B6B), Color(0xFFFF8E8E)])
                          : LinearGradient(
                              colors: _currentModel != null 
                                ? _getProviderColors(_currentModel!.provider)
                                : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.2)],
                            ),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: (_isRecording ? const Color(0xFFFF6B6B) : Colors.white).withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(25),
                        onTap: _isTranscribing 
                          ? null 
                          : (_isRecording ? _stopRecording : _startRecording),
                        child: Container(
                          width: 45,
                          height: 45,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(25),
                          ),
                          child: Icon(
                            _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(width: 10),
                
                // Enhanced Text Input Field with Glass Effect
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 120),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: TextField(
                      controller: _controller,
                      maxLines: null,
                      textInputAction: TextInputAction.newline,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white,
                      ),
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        hintText: _currentModel != null 
                          ? "Ask ${_currentModel!.provider} anything..."
                          : "Type your message...",
                        hintStyle: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 16,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(width: 10),
                
                // Enhanced Send Button with Glass Effect
                Padding(
                  padding: const EdgeInsets.only(right:3.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _currentModel != null 
                          ? _getProviderColors(_currentModel!.provider)
                          : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.2)],
                      ),
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(25),
                        onTap: _isLoading ? null : _callFlootify,
                        child: Container(
                          width: 45,
                          height: 45,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(25),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation(Colors.white),
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

List<Color> _getProviderColors(String provider) {
  switch (provider.toLowerCase()) {
    case 'novita':
      return [const Color(0xFF3B82F6), const Color(0xFF1E40AF)];
    case 'fireworks ai':
      return [const Color(0xFFEF4444), const Color(0xFFDC2626)];
    case 'groq':
      return [const Color(0xFF10B981), const Color(0xFF059669)];
    case 'featherless ai':
      return [const Color(0xFF8B5CF6), const Color(0xFF7C3AED)];
    default:
      return [const Color(0xFF6366F1), const Color(0xFF8B5CF6)];
  }
}

IconData _getProviderIcon(String provider) {
  switch (provider.toLowerCase()) {
    case 'novita':
      return Icons.flash_on_rounded;
    case 'fireworks ai':
      return Icons.local_fire_department_rounded;
    case 'groq':
      return Icons.speed_rounded;
    case 'featherless ai':
      return Icons.flaky_sharp;
    default:
      return Icons.psychology_rounded;
  }
}}

class _GlassChatBubble extends StatelessWidget {
  final String message;
  final bool isUser;
  final DateTime timestamp;
  final bool showAudioButton;
  final bool isSpeaking;
  final VoidCallback? onAudioPressed;
  final AIModel? currentModel;

  const _GlassChatBubble({
    required this.message,
    required this.isUser,
    required this.timestamp,
    this.showAudioButton = false,
    this.isSpeaking = false,
    this.onAudioPressed,
    this.currentModel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: currentModel != null 
                    ? _getProviderColors(currentModel!.provider)
                    : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.2)],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                currentModel != null 
                  ? _getProviderIcon(currentModel!.provider)
                  : Icons.smart_toy_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(isUser ? 20 : 6),
                    bottomRight: Radius.circular(isUser ? 6 : 20),
                  ),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
                      decoration: BoxDecoration(
                        gradient: isUser 
                            ? LinearGradient(
                                colors: currentModel != null 
                                  ? _getProviderColors(currentModel!.provider)
                                  : [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.2)],
                              )
                            : LinearGradient(
                                colors: [
                                  Colors.white.withOpacity(0.25),
                                  Colors.white.withOpacity(0.1),
                                ],
                              ),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(20),
                          topRight: const Radius.circular(20),
                          bottomLeft: Radius.circular(isUser ? 20 : 6),
                          bottomRight: Radius.circular(isUser ? 6 : 20),
                        ),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.2),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        message,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.4,
                          fontWeight: FontWeight.w400,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              offset: Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      _formatTime(timestamp),
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (showAudioButton) ...[
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: onAudioPressed,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSpeaking 
                                ? Colors.white.withOpacity(0.3)
                                : Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.3),
                            ),
                          ),
                          child: Icon(
                            isSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 12),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.white.withOpacity(0.3), Colors.white.withOpacity(0.2)],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(Icons.person_rounded, size: 20, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  List<Color> _getProviderColors(String provider) {
    switch (provider.toLowerCase()) {
      case 'novita':
        return [const Color(0xFF3B82F6), const Color(0xFF1E40AF)];
      case 'fireworks ai':
        return [const Color(0xFFEF4444), const Color(0xFFDC2626)];
      case 'groq':
        return [const Color(0xFF10B981), const Color(0xFF059669)];
      case 'featherless ai':
        return [const Color(0xFF8B5CF6), const Color(0xFF7C3AED)];
      default:
        return [const Color(0xFF6366F1), const Color(0xFF8B5CF6)];
    }
  }

  IconData _getProviderIcon(String provider) {
    switch (provider.toLowerCase()) {
      case 'novita':
        return Icons.flash_on_rounded;
      case 'fireworks ai':
        return Icons.local_fire_department_rounded;
      case 'groq':
        return Icons.speed_rounded;
      case 'featherless ai':
        return Icons.flaky_sharp;
      default:
        return Icons.psychology_rounded;
    }
  }

  String _formatTime(DateTime timestamp) {
    return '${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}';
  }
}