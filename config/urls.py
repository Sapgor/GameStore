from django.contrib import admin
from django.urls import path, include
from django.conf import settings
from django.conf.urls.static import static

from config.settings import BASE_DIR
from games.views_web import index
from users.views_web import login_view, register_view, logout_view, profile_view

urlpatterns = [
    path('admin/', admin.site.urls),

    # Веб-маршруты
    path('', index, name='home'),
    path('login/', login_view, name='login'),
    path('register/', register_view, name='register'),
    path('logout/', logout_view, name='logout'),
    path('profile/', profile_view, name='profile'),
    path('cart/', include('cart.urls')),

    # API-маршруты
    path('api/users/', include('users.urls')),
    path('api/games/', include('games.urls')),
    path('api/orders/', include('orders.urls')),
    path('api/payments/', include('payments.urls')),
    path('api/reviews/', include('reviews.urls')),
    path('api/audit/', include('audit.urls')),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
    urlpatterns += static(settings.STATIC_URL, document_root=BASE_DIR / 'static')