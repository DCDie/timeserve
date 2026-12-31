package com.example.e_stand_assistant

import android.app.Activity
import android.content.Intent
import android.os.Bundle

// Принимает timeserve://stand-login из Telegram или браузера и отдаёт уже запущенному
// MainActivity. Фильтр прямо на MainActivity (singleTop, поверх него открыта
// вкладка) создал бы второй экземпляр и второй Flutter на тех же файлах Hive.
class AuthRedirectActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // NEW_TASK находит задачу MainActivity, откуда бы ни пришла ссылка,
        // CLEAR_TOP закрывает вкладку над ним, SINGLE_TOP даёт onNewIntent.
        startActivity(
            Intent(Intent.ACTION_VIEW, intent.data, this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            ),
        )
        finish()
    }
}
