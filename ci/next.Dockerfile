FROM node:24-bookworm-slim
WORKDIR /srv
COPY --chown=node:node app/ ./
ENV NODE_ENV=production HOSTNAME=0.0.0.0
USER node
CMD ["node", "apps/with-docker/server.js"]
