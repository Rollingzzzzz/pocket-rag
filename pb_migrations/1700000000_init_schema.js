migrate((db) => {
    const dao = new Dao(db);

    // 1. Documents Collection
    try {
        dao.findCollectionByNameOrId("documents");
    } catch (e) {
        const docsCollection = new Collection({
            id: "documents_coll",
            name: "documents",
            type: "base",
            listRule: "user = @request.auth.id",
            viewRule: "user = @request.auth.id",
            createRule: "@request.auth.id != ''",
            updateRule: "user = @request.auth.id",
            deleteRule: "user = @request.auth.id",
            schema: [
                {
                    name: "user",
                    type: "relation",
                    required: true,
                    options: {
                        collectionId: "_pb_users_auth_",
                        cascadeDelete: true,
                        minSelect: 1,
                        maxSelect: 1
                    }
                },
                {
                    name: "name",
                    type: "text",
                    required: true
                },
                {
                    name: "file",
                    type: "file",
                    required: true,
                    options: {
                        maxSelect: 1,
                        maxSize: 26214400,
                        mimeTypes: ["application/pdf"]
                    }
                },
                {
                    name: "status",
                    type: "text",
                    required: false
                }
            ]
        });
        dao.saveCollection(docsCollection);
    }

    // 2. Messages Collection
    try {
        dao.findCollectionByNameOrId("messages");
    } catch (e) {
        const msgsCollection = new Collection({
            id: "messages_coll",
            name: "messages",
            type: "base",
            listRule: "user = @request.auth.id",
            viewRule: "user = @request.auth.id",
            createRule: "@request.auth.id != ''",
            updateRule: "user = @request.auth.id",
            deleteRule: "user = @request.auth.id",
            schema: [
                {
                    name: "user",
                    type: "relation",
                    required: true,
                    options: {
                        collectionId: "_pb_users_auth_",
                        cascadeDelete: true,
                        minSelect: 1,
                        maxSelect: 1
                    }
                },
                {
                    name: "question",
                    type: "text",
                    required: true
                },
                {
                    name: "answer",
                    type: "text",
                    required: false
                }
            ]
        });
        dao.saveCollection(msgsCollection);
    }

    // 3. Worker Admin User
    try {
        const admin = new Admin();
        admin.email = "worker_admin@pocketbase.local";
        admin.setPassword("password123456");
        dao.saveAdmin(admin);
    } catch (err) {
        // Admin already exists
    }
}, (db) => {
    // Rollback logic
})
