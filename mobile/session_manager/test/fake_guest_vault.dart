import 'package:kuarpass/src/guest/guest_vault_repository.dart';
import 'package:flutter/services.dart';

class FakeGuestVault implements GuestVaultRepository {
  FakeGuestVault([this.vault = GuestVault.empty]);

  GuestVault vault;
  bool failLoad = false;
  bool failSave = false;
  int saves = 0;

  @override
  Future<GuestVault> load() async {
    if (failLoad) throw PlatformException(code: 'storage_read_failed');
    return vault;
  }

  @override
  Future<void> save(GuestVault value) async {
    if (failSave) throw PlatformException(code: 'storage_write_failed');
    saves++;
    vault = GuestVault.decode(value.encode());
  }

  @override
  Future<void> enterGuestMode() async {}
  @override
  Future<bool> isGuestActive() async => true;
  @override
  Future<void> leaveGuestMode() async {}
}
