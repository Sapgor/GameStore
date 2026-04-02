document.addEventListener('DOMContentLoaded', function() {
    const body = document.body;
    const themeSelect = document.querySelector('select[name="theme"]');

    // Синхронизируем localStorage с серверным значением темы
    const isDarkTheme = body.classList.contains('dark-theme');
    localStorage.setItem('userTheme', isDarkTheme ? 'dark' : 'light');

    // Синхронизируем селект на странице профиля
    if (themeSelect) {
        themeSelect.value = isDarkTheme ? 'dark' : 'light';

        themeSelect.addEventListener('change', function() {
            if (this.value === 'dark') {
                body.classList.add('dark-theme');
                localStorage.setItem('userTheme', 'dark');
            } else {
                body.classList.remove('dark-theme');
                localStorage.setItem('userTheme', 'light');
            }
            console.log('🎨 Тема изменена (временно):', this.value);
        });
    }

    // Горячая клавиша Ctrl+T для переключения темы
    document.addEventListener('keydown', function(e) {
        if (e.ctrlKey && e.key.toLowerCase() === 't') {
            e.preventDefault();
            const isDark = body.classList.toggle('dark-theme');
            const newTheme = isDark ? 'dark' : 'light';

            localStorage.setItem('userTheme', newTheme);
            if (themeSelect) themeSelect.value = newTheme;

            // Создаём уведомление
            const notification = document.createElement('div');
            notification.innerHTML = '🎨 Тема: ' + (newTheme === 'dark' ? 'Тёмная' : 'Светлая') +
                '<br><small>(Сохраните в профиле для постоянного применения)</small>';

            // Применяем стили через отдельные свойства (без шаблонных строк!)
            Object.assign(notification.style, {
                position: 'fixed',
                top: '20px',
                right: '20px',
                padding: '15px 25px',
                background: newTheme === 'dark' ? '#2d3748' : '#48bb78',
                color: 'white',
                borderRadius: '8px',
                boxShadow: '0 4px 15px rgba(0,0,0,0.3)',
                zIndex: '9999',
                fontSize: '14px',
                lineHeight: '1.4',
                animation: 'slideIn 0.3s, fadeOut 0.5s 3s forwards'
            });

            document.body.appendChild(notification);
            setTimeout(() => notification.remove(), 3500);
        }
    });

    console.log('✅ GameStore initialized! Theme from server:', isDarkTheme ? 'Dark' : 'Light');
});

// Добавляем анимации
const style = document.createElement('style');
style.textContent =
    '@keyframes slideIn {' +
        'from { transform: translateX(400px); opacity: 0; }' +
        'to { transform: translateX(0); opacity: 1; }' +
    '}' +
    '@keyframes fadeOut {' +
        'from { opacity: 1; }' +
        'to { opacity: 0; }' +
    '}';
document.head.appendChild(style);