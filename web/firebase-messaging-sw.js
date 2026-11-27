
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

// Firebase Messaging can receive background push messages.
// We will configure notification behavior and click handling
// when we connect the FastAPI notification sender.
