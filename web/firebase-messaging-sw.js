
importScripts(
  'https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js'
);
importScripts(
  'https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js'
);

firebase.initializeApp({
  apiKey: 'AIzaSyAhuSX7FioVchw6dkpyVt_QxjGvWjbPQBA',
  authDomain: 'acadease-4964a.firebaseapp.com',
  projectId: 'acadease-4964a',
  storageBucket: 'acadease-4964a.firebasestorage.app',
  messagingSenderId: '35319223288',
  appId: '1:35319223288:web:1ce6d35d0b4bc4c569bc0d'
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log('[Acadease] Background message:', payload);

  // Avoid duplicate notifications when Firebase
  // automatically displays a notification payload.
  if (payload.notification) {
    return;
  }

  const title = payload.data?.title || 'Acadease';

  const options = {
    body: payload.data?.body || 'You have a new notification.',
    icon: '/favicon.png',
    badge: '/favicon.png',
    data: payload.data || {}
  };

  return self.registration.showNotification(title, options);
});

// Firebase Messaging can receive background push messages.
// We will configure notification behavior and click handling
// when we connect the FastAPI notification sender.
