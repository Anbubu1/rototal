const { WebSocketServer } = require('ws');

const port = 8070
const wss = new WebSocketServer({ port });

wss.on('connection', (socket) => {
    console.log('Client connected!');

    // Listen for messages from the client
    socket.on('message', async (msg) => {
        console.log("message!",msg)
    });

    socket.on('close', () => {
        console.log('Client disconnected');
    });
});

console.log('WebSocket server is running on ws://localhost:' + port);