// Use an in-memory browser session even on shared machines.
const sdk = 'https://www.gstatic.com/firebasejs/11.10.0/';
const ready = Promise.all([import(sdk+'firebase-app.js'),import(sdk+'firebase-auth.js')])
  .then(async ([app, auth]) => {
    const client=auth.getAuth(app.initializeApp(window.driftConfig));
    await auth.setPersistence(client,auth.inMemoryPersistence);
    return {auth,client};
  });
window.driftGoogle = async function() {
  const {auth,client}=await ready;
  const provider=new auth.GoogleAuthProvider();
  provider.setCustomParameters({prompt:'select_account'});
  const {user}=await auth.signInWithPopup(client,provider);
  try {
    return JSON.stringify({refresh:user.refreshToken, name:user.displayName});
  } finally {await auth.signOut(client);}
};
