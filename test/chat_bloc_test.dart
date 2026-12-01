import 'package:flutter_test/flutter_test.dart';
import 'package:goban/features/chat/bloc/chat_bloc.dart';
import 'package:goban/features/chat/bloc/chat_event.dart';
import 'package:goban/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('rejects chat access and oversized messages outside an order', () async {
    final database = DatabaseService.forTesting(databaseFactoryFfi);
    await database.initialize();
    await _insertUser(database, 'customer-1', 'customer');
    await _insertUser(database, 'technician-1', 'technician');
    await _insertUser(database, 'other-user', 'customer');
    await database.execute(
      '''INSERT INTO orders (
           id, customer_id, technician_id, service_type, status,
           customer_lat, customer_lng
         ) VALUES (?, ?, ?, ?, ?, ?, ?)''',
      [
        'order-1',
        'customer-1',
        'technician-1',
        'tambal_ban',
        'accepted',
        -6.2,
        106.8,
      ],
    );
    final bloc = ChatBloc(db: database)..setCurrentUserId('other-user');

    final unauthorized = _dispatchForError(
      bloc,
      const ChatLoadMessages('order-1'),
    );
    expect((await unauthorized).message, 'Pesan tidak dapat dimuat.');

    bloc.setCurrentUserId('customer-1');
    final oversized = _dispatchForError(
      bloc,
      ChatSendMessage(
        orderId: 'order-1',
        senderId: 'customer-1',
        message: 'x' * 1001,
      ),
    );
    expect((await oversized).message, contains('maksimal 1000'));
    expect(await database.query('SELECT id FROM chats'), isEmpty);

    await bloc.close();
    await database.close();
  });
}

Future<void> _insertUser(
  DatabaseService database,
  String id,
  String role,
) {
  return database.execute(
    '''INSERT INTO users (id, email, full_name, role, password_hash)
       VALUES (?, ?, ?, ?, ?)''',
    [id, '$id@example.com', id, role, 'hash'],
  );
}

Future<ChatError> _dispatchForError(ChatBloc bloc, ChatEvent event) async {
  final error = bloc.stream.firstWhere((state) => state is ChatError);
  bloc.add(event);
  return await error as ChatError;
}
