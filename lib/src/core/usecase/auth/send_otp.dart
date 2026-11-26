import 'package:salud_ulv_app/src/core/repositories/repos/otp_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/check_connection_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/auth_usecase.dart';

class SendOtpUsecase implements ISendOTPUseCase {
  final ICheckConnectionRepo checkConnectionRepo;
  final IOtpRepo otpRepo;

  const SendOtpUsecase(this.checkConnectionRepo, this.otpRepo);

  @override
  Future<void> execute(String email) async {
    // Antes, sin conexión según connectivity_plus, esto terminaba SIN ERROR y la
    // pantalla mostraba "Código de verificación enviado" sin haber enviado nada.
    // Ahora se intenta siempre: si de verdad no hay red, la petición falla con
    // un mensaje claro.
    await checkConnectionRepo.hasConnection();

    await otpRepo.sendOTP(email);
  }
}
