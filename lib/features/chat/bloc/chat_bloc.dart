import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../models/chat_model.dart';
import '../../../core/utils/validators.dart';
import '../../../services/database_service.dart';
import 'chat_event.dart';

/// Chat BLoC for customer↔technician messaging
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final DatabaseService _db;
  String? _currentUserId;

  ChatBloc({DatabaseService? db})
      : _db = db ?? DatabaseService.instance,
        super(const ChatInitial()) {
    on<ChatLoadMessages>(_onLoadMessages);
    on<ChatSendMessage>(_onSendMessage);
  }

  void setCurrentUserId(String userId) {
    _currentUserId = userId;
  }

  Future<void> _onLoadMessages(
    ChatLoadMessages event,
    Emitter<ChatState> emit,
  ) async {
    emit(const ChatLoading());
    try {
      if (!await _canAccessOrder(event.orderId, _currentUserId)) {
        emit(const ChatError('Pesan tidak dapat dimuat.'));
        return;
      }
      final results = await _db.query(
        '''SELECT c.*, u.full_name as sender_name, u.avatar_url as sender_avatar
           FROM chats c
           LEFT JOIN users u ON c.sender_id = u.id
           WHERE c.order_id = ?
           ORDER BY c.created_at ASC''',
        [event.orderId],
      );

      final messages = results.map((m) {
        return ChatModel.fromMap(m, currentUserId: _currentUserId);
      }).toList();

      emit(ChatLoaded(messages));
    } catch (_) {
      emit(const ChatError('Pesan belum dapat dimuat. Silakan coba lagi.'));
    }
  }

  Future<void> _onSendMessage(
    ChatSendMessage event,
    Emitter<ChatState> emit,
  ) async {
    try {
      if (event.senderId != _currentUserId ||
          !await _canAccessOrder(event.orderId, _currentUserId)) {
        emit(const ChatError('Pesan tidak dapat dikirim.'));
        return;
      }
      final message = event.message.trim();
      if (message.isEmpty || message.length > Validators.maxChatMessageLength) {
        emit(const ChatError('Pesan harus berisi maksimal 1000 karakter.'));
        return;
      }
      final messageId = const Uuid().v4();
      final now = DateTime.now();

      await _db.execute(
        '''INSERT INTO chats (id, order_id, sender_id, message, created_at)
           VALUES (?, ?, ?, ?, ?)''',
        [
          messageId,
          event.orderId,
          event.senderId,
          message,
          now.toIso8601String()
        ],
      );

      await _db.sync();

      // Reload messages
      add(ChatLoadMessages(event.orderId));
    } catch (_) {
      emit(const ChatError('Pesan belum dapat dikirim. Silakan coba lagi.'));
    }
  }

  Future<bool> _canAccessOrder(String orderId, String? userId) async {
    if (orderId.trim().isEmpty || userId == null || userId.trim().isEmpty) {
      return false;
    }
    final orders = await _db.query(
      'SELECT id FROM orders WHERE id = ? AND (customer_id = ? OR technician_id = ?)',
      [orderId, userId, userId],
    );
    return orders.isNotEmpty;
  }
}
