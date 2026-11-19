FROM node:22-bookworm-slim
WORKDIR /app
COPY server/package.json server/package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force
COPY --chown=node:node server/ ./
COPY --chown=node:node game-backend-contract.json ./
USER node
ENV NODE_ENV=production
EXPOSE 3000
CMD ["node", "index.mjs"]
