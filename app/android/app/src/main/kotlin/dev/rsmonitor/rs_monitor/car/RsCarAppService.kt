package dev.rsmonitor.rs_monitor.car

import android.content.Intent
import androidx.car.app.CarAppService
import androidx.car.app.Screen
import androidx.car.app.Session
import androidx.car.app.validation.HostValidator
import dev.rsmonitor.rs_monitor.engine.EngineHolder

/**
 * Entrada do Android Auto. Uso pessoal (modo desenvolvedor + fontes desconhecidas):
 * não há categoria da Car App Library para painel de veículo, então aceita qualquer host.
 */
class RsCarAppService : CarAppService() {
    override fun createHostValidator(): HostValidator = HostValidator.ALLOW_ALL_HOSTS_VALIDATOR

    override fun onCreateSession(): Session = RsSession()
}

class RsSession : Session() {
    override fun onCreateScreen(intent: Intent): Screen {
        // Garante o núcleo em Dart rodando mesmo com o app fechado no celular.
        EngineHolder.get(carContext)
        return DashboardScreen(carContext)
    }
}
