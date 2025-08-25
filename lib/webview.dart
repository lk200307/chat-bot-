import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:permission_handler/permission_handler.dart';
import 'openai_service.dart'; // <- Voyage API call karana service eka

class ChatHistory {
  final String id;
  final String title;
  final DateTime timestamp;
  final List<Map<String, String>> messages;

  ChatHistory({
    required this.id,
    required this.title,
    required this.timestamp,
    required this.messages,
  });
}

class Webview extends StatefulWidget {
  const Webview({super.key});

  @override
  State<Webview> createState() => _WebviewState();
}

class _WebviewState extends State<Webview> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = [];
  final OpenAIService _aiService = OpenAIService();

  // Chat history management
  final List<ChatHistory> _chatHistory = [];
  String? _currentChatId;

  // Voice recording
  late stt.SpeechToText _speechToText;
  bool _isListening = false;
  bool _speechEnabled = false;
  String _wordsSpoken = "";

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  void _initSpeech() async {
    _speechToText = stt.SpeechToText();
    _speechEnabled = await _speechToText.initialize(
      onStatus: (status) {
        setState(() {
          _isListening = status == 'listening';
        });
      },
      onError: (error) {
        print('Speech recognition error: $error');
        setState(() {
          _isListening = false;
        });
      },
    );
  }

  void _startListening() async {
    // Request microphone permission
    var status = await Permission.microphone.request();
    if (status != PermissionStatus.granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission denied')),
      );
      return;
    }

    if (_speechEnabled && !_isListening) {
      setState(() {
        _wordsSpoken = "";
      });

      await _speechToText.listen(
        onResult: (result) {
          setState(() {
            _wordsSpoken = result.recognizedWords;
            _controller.text = _wordsSpoken;
          });
        },
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        localeId: 'en_US',
        // 'si-LK', // You can change this to 'si_LK' for Sinhala if available
        cancelOnError: true,
        listenMode: stt.ListenMode.confirmation,
      );
    }
  }

  void _stopListening() async {
    if (_isListening) {
      await _speechToText.stop();
      setState(() {
        _isListening = false;
      });
    }
  }

  void _saveCurrentChat() {
    if (_messages.isNotEmpty && _currentChatId == null) {
      // Create new chat history entry
      String title =
          _messages.first['text']?.substring(
            0,
            _messages.first['text']!.length > 30
                ? 30
                : _messages.first['text']!.length,
          ) ??
          "New Chat";
      if (title.length >= 30) title += "...";

      String chatId = DateTime.now().millisecondsSinceEpoch.toString();

      setState(() {
        _chatHistory.insert(
          0,
          ChatHistory(
            id: chatId,
            title: title,
            timestamp: DateTime.now(),
            messages: List.from(_messages),
          ),
        );
        _currentChatId = chatId;
      });
    } else if (_currentChatId != null) {
      // Update existing chat
      int index = _chatHistory.indexWhere((chat) => chat.id == _currentChatId);
      if (index != -1) {
        setState(() {
          _chatHistory[index] = ChatHistory(
            id: _currentChatId!,
            title: _chatHistory[index].title,
            timestamp: _chatHistory[index].timestamp,
            messages: List.from(_messages),
          );
        });
      }
    }
  }

  void _loadChat(ChatHistory chat) {
    setState(() {
      _messages.clear();
      _messages.addAll(List.from(chat.messages));
      _currentChatId = chat.id;
    });
  }

  void _newChat() {
    _saveCurrentChat();
    setState(() {
      _messages.clear();
      _currentChatId = null;
    });
  }

  void _deleteChat(String chatId) {
    setState(() {
      _chatHistory.removeWhere((chat) => chat.id == chatId);
      if (_currentChatId == chatId) {
        _messages.clear();
        _currentChatId = null;
      }
    });
  }

  void _sendMessage() async {
    if (_controller.text.trim().isEmpty) return;

    String userMessage = _controller.text.trim();
    setState(() {
      _messages.add({"role": "user", "text": userMessage});
      _controller.clear();
      _isLoading = true;
    });

    try {
      String aiResponse = await _aiService.sendMessage(userMessage);
      setState(() {
        _messages.add({"role": "ai", "text": aiResponse});
        _isLoading = false;
      });
      _saveCurrentChat();
    } catch (e) {
      setState(() {
        _messages.add({"role": "ai", "text": "⚠️ Error: $e"});
        _isLoading = false;
      });
      _saveCurrentChat();
    }
  }

  Widget _buildChatHistoryItem(ChatHistory chat) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: _currentChatId == chat.id ? Colors.grey[200] : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        dense: true,
        title: Text(
          chat.title,
          style: const TextStyle(fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          _formatTime(chat.timestamp),
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        onTap: () => _loadChat(chat),
        trailing: PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, size: 16),
          onSelected: (value) {
            if (value == 'delete') {
              _deleteChat(chat.id);
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 16),
                  SizedBox(width: 8),
                  Text('Delete'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    DateTime now = DateTime.now();
    Duration difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // LEFT SIDEBAR
          Container(
            width: 250,
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text(
                    "Zero + ",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      minimumSize: const Size.fromHeight(45),
                    ),
                    onPressed: _newChat,
                    child: const Text(
                      "+ New Chat",
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
                const Divider(),

                // Chat History Section
                const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8.0,
                  ),
                  child: Text(
                    "Recent Chats",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ),

                Expanded(
                  child: _chatHistory.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Text(
                              "No chat history yet.\nStart a conversation!",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _chatHistory.length,
                          itemBuilder: (context, index) {
                            return _buildChatHistoryItem(_chatHistory[index]);
                          },
                        ),
                ),
              ],
            ),
          ),

          // RIGHT CONTENT AREA
          Expanded(
            child: Container(
              color: Colors.grey[100],
              child: Column(
                children: [
                  // TOP GREETING TEXT
                  const Padding(
                    padding: EdgeInsets.all(32.0),
                    child: Text(
                      "Good day! How may I assist you today?",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  // MESSAGES AREA
                  Expanded(
                    child: _messages.isEmpty
                        ? const Center(
                            child: Text(
                              "Start a new conversation or select from chat history",
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 16,
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: _messages.length,
                            itemBuilder: (context, index) {
                              final msg = _messages[index];
                              bool isUser = msg["role"] == "user";
                              return Align(
                                alignment: isUser
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Card(
                                  color: isUser ? Colors.blue : Colors.white,
                                  child: Padding(
                                    padding: const EdgeInsets.all(12.0),
                                    child: Text(
                                      msg["text"] ?? "",
                                      style: TextStyle(
                                        color: isUser
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: CircularProgressIndicator(),
                    ),

                  // Voice Recognition Status
                  if (_isListening)
                    Container(
                      padding: const EdgeInsets.all(8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.mic, color: Colors.red),
                          const SizedBox(width: 8),
                          const Text(
                            "Listening...",
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // CHAT BOX
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    margin: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            decoration: const InputDecoration(
                              hintText: "What's in your mind?...",
                              border: InputBorder.none,
                            ),
                            onSubmitted: (_) => _sendMessage(),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            _isListening ? Icons.mic : Icons.mic_none,
                            color: _isListening ? Colors.red : null,
                          ),
                          onPressed: _isListening
                              ? _stopListening
                              : _startListening,
                        ),
                        IconButton(
                          icon: const Icon(Icons.send),
                          onPressed: _sendMessage,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
